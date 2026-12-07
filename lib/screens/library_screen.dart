import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../models/models.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../widgets/account_section.dart';
import '../widgets/cover_image.dart';
import '../widgets/track_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/interactions.dart';
import '../widgets/pull_to_refresh.dart';
import '../widgets/undo.dart';
import 'detail_screens.dart';

/// 我的：本地收藏 / 自建歌单 / 历史（游客态全部本地数据）
class LibraryScreen extends StatelessWidget {
  final int initialTab;
  const LibraryScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab.clamp(0, 3),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('我的'),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: '设置',
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: '收藏歌曲'),
              Tab(text: '收藏歌单/专辑'),
              Tab(text: '本地歌单'),
              Tab(text: '历史播放'),
            ],
          ),
        ),
        // 宽屏自适应：四个页签的列表统一限宽居中（表单类页面
        // 口径 800），不再拉满整窗；AppBar/页签条为页面 chrome
        // 保持满宽。compact 下约束不起作用。
        // 顶部账号行是页面 chrome（同 AppBar 口径满宽），不入限宽列。
        body: const Column(
          children: [
            AccountBar(),
            Expanded(
              child: ConstrainedCenter(
                child: TabBarView(
                  children: [
                    _FavTracksTab(),
                    _FavCollectionsTab(),
                    _MyPlaylistsTab(),
                    _HistoryTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavTracksTab extends StatelessWidget {
  const _FavTracksTab();
  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryService>();
    final tracks = library.favoriteTracks;
    if (tracks.isEmpty) {
      // 空态也要能下拉：用户可能刚在别处收藏完回来，习惯性下拉一下。
      return AppRefresh(
        onRefresh: () => library.refreshLocal(),
        child: const ScrollableFill(
          child: EmptyState(
            '还没有收藏的歌曲',
            icon: Icons.favorite_border,
          ),
        ),
      );
    }
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.play_arrow),
          title: Text('播放全部 (${tracks.length})'),
          onTap: () => context.read<PlayerService>().playQueue(tracks, 0),
        ),
        Expanded(
          child: AppRefresh(
            onRefresh: () => library.refreshLocal(),
            child: ListView.builder(
            physics: refreshPhysicsFor(context),
            itemCount: tracks.length,
            // P2：进场错峰。ListView.builder 懒加载只渲染可见行，
            // 每行只付一次 180ms 的 opacity/translate，滚动到新行才
            // 显现，不造成整表一次重绘。
            itemBuilder: (context, i) => StaggerIn(
              index: i,
              child: TrackTile(
                track: tracks[i],
                onTap: () => context.read<PlayerService>().playQueue(tracks, i),
              ),
            ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FavCollectionsTab extends StatelessWidget {
  const _FavCollectionsTab();
  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryService>();
    if (library.favoritePlaylists.isEmpty && library.favoriteAlbums.isEmpty) {
      return AppRefresh(
        onRefresh: () => library.refreshLocal(),
        child: const ScrollableFill(
          child: EmptyState('还没有收藏的歌单或专辑',
              icon: Icons.collections_bookmark_outlined),
        ),
      );
    }
    return AppRefresh(
      onRefresh: () => library.refreshLocal(),
      child: ListView(
      physics: refreshPhysicsFor(context),
      children: [
        for (final p in library.favoritePlaylists)
          ListTile(
            leading: CoverImage(cover: p.cover, width: 52, height: 52),
            title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('歌单 · ${p.countTracks} 首'),
            trailing: IconButton(
              icon: const Icon(Icons.favorite),
              tooltip: '取消收藏歌单',
              onPressed: () => unfavoritePlaylist(context, library, p),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => PlaylistDetailScreen(playlist: p)),
            ),
          ),
        for (final a in library.favoriteAlbums)
          ListTile(
            leading: CoverImage(cover: a.cover, width: 52, height: 52),
            title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('专辑 · ${a.artistNames}'),
            trailing: IconButton(
              icon: const Icon(Icons.favorite),
              tooltip: '取消收藏专辑',
              onPressed: () => unfavoriteAlbum(context, library, a),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => AlbumDetailScreen(album: a)),
            ),
          ),
      ],
      ),
    );
  }
}

class _MyPlaylistsTab extends StatelessWidget {
  const _MyPlaylistsTab();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryService>();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('新建歌单'),
        onPressed: () => _create(context),
      ),
      body: library.myPlaylists.isEmpty
          ? AppRefresh(
              onRefresh: () => library.refreshLocal(),
              child: const ScrollableFill(
                child: EmptyState('还没有本地歌单',
                    icon: Icons.queue_music_outlined),
              ),
            )
          : AppRefresh(
            onRefresh: () => library.refreshLocal(),
            child: ListView.builder(
              physics: refreshPhysicsFor(context),
              itemCount: library.myPlaylists.length,
              itemBuilder: (context, i) {
                final p = library.myPlaylists[i];
                return ListTile(
                  leading: CoverImage(
                    cover: p.tracks.isNotEmpty ? p.tracks.first.cover : null,
                    width: 52,
                    height: 52,
                  ),
                  title: Text(p.name),
                  subtitle: Text('${p.tracks.length} 首'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: '删除歌单',
                    onPressed: () => deletePlaylistUndoable(context, library, p),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => LocalPlaylistScreen(playlistId: p.id)),
                  ),
                );
              },
            ),
          ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建本地歌单'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '歌单名称'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('创建')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty && context.mounted) {
      await context.read<LibraryService>().createPlaylist(name);
    }
  }
}

/// 本地歌单详情
class LocalPlaylistScreen extends StatelessWidget {
  final String playlistId;
  const LocalPlaylistScreen({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryService>();
    final playlist =
        library.myPlaylists.where((p) => p.id == playlistId).firstOrNull;
    if (playlist == null) {
      return Scaffold(
          appBar: AppBar(), body: const Center(child: Text('歌单已删除')));
    }
    final tracks = playlist.tracks;
    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      body: formPage(
        context,
        Column(
        children: [
          ListTile(
            leading: const Icon(Icons.play_arrow),
            title: Text('播放全部 (${tracks.length})'),
            onTap: tracks.isEmpty
                ? null
                : () => context.read<PlayerService>().playQueue(tracks, 0),
          ),
          Expanded(
            child: tracks.isEmpty
                ? AppRefresh(
                    onRefresh: () => library.refreshLocal(),
                    child: const ScrollableFill(
                      child: EmptyState('歌单是空的，从歌曲菜单里添加',
                          icon: Icons.playlist_add),
                    ),
                  )
                : AppRefresh(
                  onRefresh: () => library.refreshLocal(),
                  child: ListView.builder(
                    physics: refreshPhysicsFor(context),
                    itemCount: tracks.length,
                    itemBuilder: (context, i) => Dismissible(
                      key: ValueKey(tracks[i].id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Theme.of(context).colorScheme.errorContainer,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        child: const Icon(Icons.delete_outline),
                      ),
                      // 侧滑删除直接给「撤销」：手势比按钮更容易误触，
                      // 而这个页面已经没有别的地方能把歌加回来。
                      onDismissed: (_) => removeTrackUndoable(
                        context,
                        library,
                        playlistId,
                        tracks[i],
                        i,
                      ),
                      child: TrackTile(
                        track: tracks[i],
                        onTap: () =>
                            context.read<PlayerService>().playQueue(tracks, i),
                      ),
                    ),
                  ),
                ),
          ),
        ],
        ),
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab();
  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryService>();
    final tracks = library.history;
    if (tracks.isEmpty) {
      return AppRefresh(
        onRefresh: () => library.refreshLocal(),
        child: const ScrollableFill(
          child: EmptyState('还没有播放历史', icon: Icons.history),
        ),
      );
    }
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.delete_sweep_outlined),
          title: const Text('清空历史'),
          onTap: () => clearHistoryUndoable(context, library, tracks),
        ),
        Expanded(
          child: AppRefresh(
            onRefresh: () => library.refreshLocal(),
            child: ListView.builder(
            physics: refreshPhysicsFor(context),
            itemCount: tracks.length,
            // P2：进场错峰。ListView.builder 懒加载只渲染可见行，
            // 每行只付一次 180ms 的 opacity/translate，滚动到新行才
            // 显现，不造成整表一次重绘。
            itemBuilder: (context, i) => StaggerIn(
              index: i,
              child: TrackTile(
                track: tracks[i],
                onTap: () => context.read<PlayerService>().playQueue(tracks, i),
              ),
            ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 破坏性操作 + 撤销
//
// 这三个入口都遵循同一顺序：**先记下恢复所需的完整对象 → 执行删除 →
// 弹出带撤销的提示**。撤销是把原对象按原位置插回，不做事务回滚。
//
// 为什么取消收藏也要撤销：收藏歌单/专辑在「我的」里是主动整理出来的
// 清单，误触一个心形就没了，且没有「刚才收藏了什么」的本地记录可查；
// 而歌曲收藏有 TrackTile 的心形常驻，随手就能补回来，所以歌曲收藏
// 不给撤销条（避免每条都弹）。
// ---------------------------------------------------------------------------

/// 取消收藏歌单（可撤销）
void unfavoritePlaylist(
  BuildContext context,
  LibraryService library,
  Playlist playlist,
) {
  final index = library.favoritePlaylists.indexWhere((p) => p.id == playlist.id);
  library.toggleFavPlaylist(playlist);
  showUndoSnackBar(
    context,
    message: '已取消收藏「${playlist.title}」',
    onUndo: () => library.restoreFavPlaylist(playlist, index: index),
  );
}

/// 取消收藏专辑（可撤销）
void unfavoriteAlbum(
  BuildContext context,
  LibraryService library,
  Album album,
) {
  final index = library.favoriteAlbums.indexWhere((a) => a.id == album.id);
  library.toggleFavAlbum(album);
  showUndoSnackBar(
    context,
    message: '已取消收藏「${album.name}」',
    onUndo: () => library.restoreFavAlbum(album, index: index),
  );
}

/// 删除本地歌单（可撤销）：整条歌单含曲目一起恢复。
void deletePlaylistUndoable(
  BuildContext context,
  LibraryService library,
  MyPlaylist playlist,
) {
  final index = library.myPlaylists.indexWhere((p) => p.id == playlist.id);
  library.deletePlaylist(playlist.id);
  showUndoSnackBar(
    context,
    message: '已删除歌单「${playlist.name}」',
    onUndo: () => library.restorePlaylist(playlist, index: index),
  );
}

/// 从本地歌单移除单曲（可撤销）
void removeTrackUndoable(
  BuildContext context,
  LibraryService library,
  String playlistId,
  Track track,
  int index,
) {
  library.removeFromPlaylist(playlistId, track.id);
  showUndoSnackBar(
    context,
    message: '已移出「${track.name}」',
    onUndo: () => library.restorePlaylistTrack(playlistId, track, index: index),
  );
}

/// 清空播放历史（可撤销）：整表快照恢复。
void clearHistoryUndoable(
  BuildContext context,
  LibraryService library,
  List<Track> snapshot,
) {
  library.clearHistory();
  showUndoSnackBar(
    context,
    message: '已清空播放历史',
    onUndo: () => library.restoreHistory(snapshot),
  );
}

/// 宽屏内容限宽包装（我的/设置等表单类页面共用）
Widget formPage(BuildContext context, Widget child) {
  if (isWide(context)) return ConstrainedCenter(child: child);
  return child;
}
