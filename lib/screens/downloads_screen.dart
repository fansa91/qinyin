import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../models/models.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/pull_to_refresh.dart';
import '../widgets/undo.dart';

/// 下载管理：多选删除、进度显示、点按播放本地文件。
/// 每条记录按实际结果标注标签状态（已写/未写/写失败）。
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final Set<String> _selected = {};
  bool _selectMode = false;

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadService>();
    final records = downloads.records;
    Future<void> refresh() async {
      // 下载记录是本地数据：重读服务内存态（并顺带核对文件是否还在，
      // 外部删了文件时列表不该继续显示它）。
      await downloads.syncWithDisk();
    }

    final Widget body = records.isEmpty && downloads.tasks.isEmpty
        ? AppRefresh(
            onRefresh: refresh,
            child: const ScrollableFill(
              child: EmptyState('还没有下载的歌曲', icon: Icons.download_outlined),
            ),
          )
        : AppRefresh(
            onRefresh: refresh,
            child: ListView(
            physics: refreshPhysicsFor(context),
            children: [
              for (final entry in downloads.tasks.entries)
                ListTile(
                  leading: const Icon(Icons.downloading),
                  title: Text(
                    entry.value.title.isEmpty
                        ? '正在下载…'
                        : entry.value.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (entry.value.artist.isNotEmpty ||
                          entry.value.format.isNotEmpty)
                        Text(
                          [
                            if (entry.value.artist.isNotEmpty)
                              entry.value.artist,
                            if (entry.value.format.isNotEmpty)
                              entry.value.format,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: entry.value.progress >= 0
                            ? entry.value.progress
                            : null,
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: '取消下载',
                    onPressed: () => downloads.cancel(entry.key),
                  ),
                ),
              for (final r in records)
                ListTile(
                  leading: _selectMode
                      ? Checkbox(
                          value: _selected.contains(r.trackId),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selected.add(r.trackId);
                            } else {
                              _selected.remove(r.trackId);
                            }
                          }),
                        )
                      : const Icon(Icons.audio_file_outlined),
                  title:
                      Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [
                      '${r.artist} · ${r.quality} · ${(r.size / 1024 / 1024).toStringAsFixed(1)} MB · ${r.formatLabel} · ${_tagLabel(r.tagStatus)}',
                      if (r.tagError.isNotEmpty) '标签问题：${r.tagError}',
                    ].join('\n'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: _selectMode
                      ? () => setState(() {
                            if (!_selected.remove(r.trackId)) {
                              _selected.add(r.trackId);
                            }
                          })
                      : () => _playLocal(context, r),
                  onLongPress: () =>
                      setState(() => _selectMode = !_selectMode),
                ),
            ],
            ),
          );
    return Scaffold(
      appBar: AppBar(
        title: const Text('下载管理'),
        actions: [
          if (_selectMode) ...[
            TextButton(
              onPressed: () => setState(() {
                _selected
                  ..clear()
                  ..addAll(records.map((r) => r.trackId));
              }),
              child: const Text('全选'),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '删除所选',
              onPressed: _selected.isEmpty
                  ? null
                  : () => _deleteSelectedUndoable(downloads),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: '退出多选',
              onPressed: () => setState(() {
                _selectMode = false;
                _selected.clear();
              }),
            ),
          ] else ...[
            if (records.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_sweep_outlined),
                tooltip: '清除已完成记录',
                onPressed: () => _confirmClearRecords(context, downloads),
              ),
            IconButton(
              icon: const Icon(Icons.checklist),
              tooltip: '多选',
              onPressed: records.isEmpty
                  ? null
                  : () => setState(() => _selectMode = true),
            ),
          ],
        ],
      ),
      body: isWide(context) ? ConstrainedCenter(child: body) : body,
    );
  }

  /// 清除已完成记录的二次确认：文案写清「仅清除记录，文件保留」
  /// 与连带后果（记录没了之后不再认本地文件），用户明确点头才清。
  Future<void> _confirmClearRecords(
    BuildContext context,
    DownloadService downloads,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除已完成记录'),
        content: const Text(
          '仅清除下载记录，已下载的歌曲文件会保留在设备上，不会被删除。\n\n'
          '清除后，这些歌曲将不再出现在下载管理中，播放时也不再自动使用本地文件。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清除记录'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await downloads.clearCompletedRecords();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已清除下载记录（文件保留）')),
        );
      }
    }
  }

  /// 删除所选：先把文件「暂存」到临时区，删完给一条可撤销提示。
  ///
  /// 顺序很重要——必须 `stageFilesForDelete` → `deleteRecords`：
  /// 暂存把文件移走但记录还在，此时 [DownloadService.localPathFor] 已判
  /// 「未下载」；紧接着 `deleteRecords` 清掉记录。撤销则把记录插回、
  /// 文件从暂存区搬回原路径。
  ///
  /// 撤销窗口关闭（点别的提示/超时）后暂存副本要清掉，否则每删一次就
  /// 在临时目录留一份音频直到系统回收——用 SnackBarAction 的回调时机
  /// 拿不到「过期」事件，所以这里用 [showUndoSnackBar] 的同批时长 +
  /// 一个定时清理，简单且不会漏。
  Future<void> _deleteSelectedUndoable(DownloadService downloads) async {
    final selected = _selected.toList();
    if (selected.isEmpty) return;
    final removed =
        downloads.records.where((r) => selected.contains(r.trackId)).toList();
    final staged = await downloads.stageFilesForDelete(selected);
    await downloads.deleteRecords(selected);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _selectMode = false;
    });
    if (removed.isEmpty) return;
    final stagedPaths = staged.values.toList();
    // 用 State.context：上面已 mounted 守卫，跨 async gap 成立
    showUndoSnackBar(
      context,
      message: '已删除 ${removed.length} 首下载',
      onUndo: () async {
        await downloads.restoreRecords(removed, backups: staged);
        if (stagedPaths.isNotEmpty) await downloads.discardStagedFiles(stagedPaths);
      },
    );
    // 撤销窗口（6s）过后副本就是垃圾：到点清掉暂存区里本次的路径。
    // 若用户在此期间点了撤销，文件已被搬回去，这里删的是不存在的
    // 路径，discardStagedFiles 内部吞掉即可。
    Future<void>.delayed(const Duration(seconds: 8), () async {
      if (stagedPaths.isNotEmpty) {
        await downloads.discardStagedFiles(stagedPaths);
      }
    });
  }

  static String _tagLabel(String tagStatus) => switch (tagStatus) {
        'tagged' => '已写标签',
        'tagged_text' => '已写标签（无封面）',
        'failed' => '标签写入失败',
        _ => '未写标签',
      };

  void _playLocal(BuildContext context, DownloadRecord r) {
    final track = Track(
      id: r.trackId,
      name: r.title,
      artists: r.artist.isEmpty
          ? const []
          : [ArtistRef(id: '', name: r.artist)],
    );
    context.read<PlayerService>().playTrack(track);
  }
}
