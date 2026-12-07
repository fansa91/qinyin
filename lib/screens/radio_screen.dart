import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../models/models.dart';
import '../services/player_service.dart';
import '../services/qishui_service.dart';
import '../widgets/cover_image.dart';
import '../widgets/track_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/pull_to_refresh.dart';
import '../widgets/skeleton.dart';
import '../widgets/undo.dart';

/// 电台页：曲目流（接口无分页 cursor，取回多少播多少）
class RadioScreen extends StatefulWidget {
  final RadioStation radio;
  const RadioScreen({super.key, required this.radio});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  late Future<List<Track>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Track>> _load() =>
      context.read<QishuiService>().radioTracks(widget.radio.id);

  /// 下拉刷新：电台是流式下发，重拉即新一批。
  /// 失败时保留当前列表并提示——把已听到的歌换成错误页是最糟的响应。
  Future<void> _refresh() async {
    try {
      final fresh = await _load();
      if (!mounted) return;
      if (fresh.isEmpty) {
        showTipSnackBar(context, '刷新失败，已保留当前内容');
        return;
      }
      setState(() => _future = Future.value(fresh));
    } catch (_) {
      if (mounted) showTipSnackBar(context, '刷新失败，已保留当前内容');
    }
  }

  @override
  Widget build(BuildContext context) {
    final radio = widget.radio;
    return Scaffold(
      appBar: AppBar(title: Text(radio.title)),
      body: FutureBuilder<List<Track>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SkeletonList();
          }
          if (snap.hasError) {
            return const EmptyState('加载失败，请检查网络',
                icon: Icons.cloud_off_outlined);
          }
          final tracks = snap.data ?? const [];
          // 宽屏自适应：内容限宽居中，曲目列表不拉满整窗
          return ConstrainedCenter(
            maxWidth: Breakpoints.listMaxWidth,
            child: AppRefresh(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: refreshPhysicsFor(context),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CoverImage(
                              cover: radio.cover,
                              width: 96,
                              height: 96,
                              radius: 48),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(radio.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge),
                                if (radio.desc.isNotEmpty)
                                  Text(radio.desc,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  icon: const Icon(Icons.play_arrow),
                                  label: const Text('播放全部'),
                                  onPressed: tracks.isEmpty
                                      ? null
                                      : () => context
                                          .read<PlayerService>()
                                          .playQueue(tracks, 0),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, i) => TrackTile(
                      track: tracks[i],
                      onTap: () =>
                          context.read<PlayerService>().playQueue(tracks, i),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
