import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/qishui_service.dart';
import '../widgets/cover_image.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/track_tile.dart';
import '../widgets/interactions.dart';
import '../widgets/pull_to_refresh.dart';
import '../widgets/undo.dart';

/// 详情页共用骨架：沉浸头部 + 播放全部 + 曲目列表
class _DetailScaffold extends StatelessWidget {
  final String title;
  final CoverArt? cover;
  final String subtitle;
  final String? meta;
  final List<Track> tracks;
  final Widget? favoriteButton;
  final VoidCallback? onPlayAll;
  final VoidCallback? onReachEnd;

  /// 下拉刷新：重新取一次详情（不切页、不清空现有列表）。
  /// 为 null 时页面不挂下拉刷新（例如数据源无对应接口）。
  final Future<void> Function()? onRefresh;

  /// 专辑语境：为 true 时列表序号即专辑曲序，逐行把
  /// (序号 1 起, 总曲目数) 传给 TrackTile 写下载标签的音轨号；
  /// 歌单/歌手等其他详情页保持 false（列表序号不是音轨号，不写）。
  final bool albumContext;

  const _DetailScaffold({
    required this.title,
    required this.cover,
    required this.subtitle,
    required this.tracks,
    this.meta,
    this.favoriteButton,
    this.onPlayAll,
    this.onReachEnd,
    this.onRefresh,
    this.albumContext = false,
  });

  /// 曲目列表 sliver（紧凑形态与宽屏双栏共用同一份构建）
  Widget _trackSliver(BuildContext context) {
    return SliverList.builder(
      itemCount: tracks.length,
      itemBuilder: (context, i) => TrackTile(
        track: tracks[i],
        trackNumber: albumContext ? i + 1 : null,
        trackTotal: albumContext ? tracks.length : null,
        onTap: () => context.read<PlayerService>().playQueue(tracks, i),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = ScrollController();
    controller.addListener(() {
      if (controller.position.pixels >
          controller.position.maxScrollExtent - 300) {
        onReachEnd?.call();
      }
    });
    // 宽屏（≥900）主从双栏：左固定信息栏（大封面 + 标题/副标题/
    // 元信息 + 播放全部），右曲目列表独立滚动；列表不再被横向
    // 拉满整窗。compact/medium 走下方原沉浸头部布局，逐字不变。
    if (isExpanded(context)) {
      return Scaffold(
        appBar: AppBar(
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [?favoriteButton],
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 360,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CoverImage(
                      cover: cover,
                      width: 312,
                      height: 312,
                      radius: 16,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (meta != null) ...[
                      const SizedBox(height: 6),
                      Text(meta!, style: Theme.of(context).textTheme.bodySmall),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: Text('播放全部 (${tracks.length})'),
                      onPressed: tracks.isEmpty ? null : onPlayAll,
                    ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(
              child: _withRefresh(
                context,
                CustomScrollView(
                  controller: controller,
                  physics: refreshPhysicsFor(context),
                  slivers: [
                    _trackSliver(context),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: _withRefresh(
        context,
        CustomScrollView(
        controller: controller,
        physics: refreshPhysicsFor(context),
        slivers: [
          SliverAppBar(
            expandedHeight: 210,
            pinned: true,
            // P2：滚动折叠时头图随 collapse 进度淡出并向下轻移，把
            // 「头图是页面内容」的信号做实。标题不在动效里：pinned
            // AppBar 已有自己的 title，再淡一次会闪跳。
            flexibleSpace: _CollapsingHeader(
              expandedHeight: 210,
              scheme: scheme,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 52, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CoverImage(
                        cover: cover,
                        width: 118,
                        height: 118,
                        radius: 12,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (subtitle.isNotEmpty)
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            if (meta != null)
                              Text(
                                meta!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [if (favoriteButton != null) favoriteButton!],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: Text('播放全部 (${tracks.length})'),
                    onPressed: tracks.isEmpty ? null : onPlayAll,
                  ),
                ],
              ),
            ),
          ),
          _trackSliver(context),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
        ),
      ),
    );
  }

  /// 详情页下拉刷新的公共装配：没有 [onRefresh] 时原样返回，
  /// 有则包一层 [AppRefresh]（沉浸头较高，触发线随之下移）。
  Widget _withRefresh(BuildContext context, Widget scrollView) {
    final refresh = onRefresh;
    if (refresh == null) return scrollView;
    return AppRefresh(onRefresh: refresh, edgeOffset: 56, child: scrollView);
  }
}

// ---------------------------------------------------------------------------

class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;
  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<Track> _tracks = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  Playlist? _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (playlist, tracks, next) = await context
          .read<QishuiService>()
          .playlistDetail(widget.playlist.id);
      if (!mounted) return;
      setState(() {
        _detail = playlist.title.isNotEmpty ? playlist : widget.playlist;
        _tracks = tracks;
        _nextCursor = next;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 下拉刷新：重取第一页。失败时保留现有列表并提示——刷新是「看看
  /// 有没有新的」，把已看到的内容清空换成错误页是最糟的响应。
  Future<void> _refresh() async {
    try {
      final (playlist, tracks, next) = await context
          .read<QishuiService>()
          .playlistDetail(widget.playlist.id);
      if (!mounted) return;
      setState(() {
        _detail = playlist.title.isNotEmpty ? playlist : widget.playlist;
        _tracks = tracks;
        _nextCursor = next;
        _loading = false;
      });
    } catch (_) {
      if (mounted) showTipSnackBar(context, '刷新失败，已保留当前内容');
    }
  }

  /// 分页续拉：同时追加进正在播的本歌单队列
  Future<void> _loadMore() async {
    if (_nextCursor == null || _loadingMore) return;
    _loadingMore = true;
    try {
      final (_, more, next) = await context
          .read<QishuiService>()
          .playlistDetail(widget.playlist.id, cursor: _nextCursor);
      if (more.isNotEmpty) {
        setState(() {
          final seen = _tracks.map((t) => t.id).toSet();
          _tracks = [..._tracks, ...more.where((t) => seen.add(t.id))];
          _nextCursor = next;
        });
        final player = context.read<PlayerService>();
        if (player.currentTrack != null &&
            _tracks.any((t) => t.id == player.currentTrack!.id)) {
          player.appendToQueue(more);
        }
      } else {
        setState(() => _nextCursor = null);
      }
    } catch (_) {
    } finally {
      _loadingMore = false;
    }
  }

  Future<List<Track>> _queueLoadMore() async {
    if (_nextCursor == null) return const [];
    final (_, more, next) = await context.read<QishuiService>().playlistDetail(
      widget.playlist.id,
      cursor: _nextCursor,
    );
    _nextCursor = next;
    if (mounted && more.isNotEmpty) {
      setState(() {
        final seen = _tracks.map((t) => t.id).toSet();
        _tracks = [..._tracks, ...more.where((t) => seen.add(t.id))];
      });
    }
    return more;
  }

  @override
  Widget build(BuildContext context) {
    final playlist = _detail ?? widget.playlist;
    final library = context.watch<LibraryService>();
    if (_loading) {
      return const Scaffold(body: _DetailSkeleton());
    }
    return _DetailScaffold(
      title: playlist.title,
      cover: playlist.cover,
      subtitle: playlist.desc,
      meta:
          '${playlist.countTracks} 首 · 收藏 ${formatCount(playlist.countCollected)}',
      tracks: _tracks,
      onReachEnd: _loadMore,
      onRefresh: _refresh,
      onPlayAll: () => context.read<PlayerService>().playQueue(
        _tracks,
        0,
        loadMore: _nextCursor == null ? null : _queueLoadMore,
      ),
      favoriteButton: IconButton(
        icon: Icon(
          library.isFavPlaylist(playlist.id)
              ? Icons.favorite
              : Icons.favorite_border,
        ),
        tooltip: '收藏歌单',
        onPressed: () => library.toggleFavPlaylist(playlist),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class AlbumDetailScreen extends StatefulWidget {
  final Album album;
  const AlbumDetailScreen({super.key, required this.album});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  late Future<(Album, List<Track>)> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(Album, List<Track>)> _load() =>
      context.read<QishuiService>().albumDetail(widget.album.id);

  /// 下拉刷新：换一个 Future 让 FutureBuilder 重跑。失败由 FutureBuilder
  /// 的 error 分支给出（不会保留旧列表，因为专辑详情是整份数据）。
  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // 错误页由 FutureBuilder 呈现，这里吞掉避免下拉指示器卡住
    }
  }

  @override
  Widget build(BuildContext context) {
    final album = widget.album;
    final library = context.watch<LibraryService>();
    return FutureBuilder<(Album, List<Track>)>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: _DetailSkeleton());
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              '加载失败，请检查网络',
              icon: Icons.cloud_off_outlined,
            ),
          );
        }
        final (info, tracks) = snap.data!;
        final detail = info.name.isNotEmpty ? info : album;
        return _DetailScaffold(
          title: detail.name,
          cover: detail.cover,
          subtitle: detail.artistNames,
          meta:
              '${detail.countTracks > 0 ? detail.countTracks : tracks.length} 首 · ${formatEpochSeconds(detail.releaseDate)}',
          tracks: tracks,
          albumContext: true,
          onRefresh: _refresh,
          onPlayAll: () => context.read<PlayerService>().playQueue(tracks, 0),
          favoriteButton: IconButton(
            icon: Icon(
              library.isFavAlbum(detail.id)
                  ? Icons.favorite
                  : Icons.favorite_border,
            ),
            tooltip: '收藏专辑',
            onPressed: () => library.toggleFavAlbum(detail),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------

class ArtistScreen extends StatefulWidget {
  final ArtistRef artist;
  const ArtistScreen({super.key, required this.artist});

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  late Future<(ArtistRef, List<Track>, List<Album>)> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(ArtistRef, List<Track>, List<Album>)> _load() =>
      context.read<QishuiService>().artistDetail(widget.artist.id);

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // 错误页由 FutureBuilder 呈现
    }
  }

  @override
  Widget build(BuildContext context) {
    final artist = widget.artist;
    return FutureBuilder<(ArtistRef, List<Track>, List<Album>)>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: _DetailSkeleton());
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              '加载失败，请检查网络',
              icon: Icons.cloud_off_outlined,
            ),
          );
        }
        final (info, tracks, albums) = snap.data!;
        return Scaffold(
          appBar: AppBar(
            title: Text(info.name.isNotEmpty ? info.name : artist.name),
          ),
          // 宽屏自适应：内容限宽居中（头部信息量小，不做双栏），
          // 专辑网格按卡片最大宽自动增列
          body: ConstrainedCenter(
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
                          cover: info.avatar ?? artist.avatar,
                          width: 84,
                          height: 84,
                          radius: 42,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            info.name,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SectionHeader('热门歌曲')),
                SliverList.builder(
                  itemCount: tracks.length,
                  itemBuilder: (context, i) => TrackTile(
                    track: tracks[i],
                    rank: i + 1,
                    onTap: () =>
                        context.read<PlayerService>().playQueue(tracks, i),
                  ),
                ),
                if (albums.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SectionHeader('热门专辑')),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: Breakpoints.cardMaxExtent,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.85,
                          ),
                      delegate: SliverChildBuilderDelegate((context, i) {
                        final a = albums[i];
                        return InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => AlbumDetailScreen(album: a),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 1,
                                child: CoverImage(
                                  cover: a.cover,
                                  radius: 12,
                                  small: false,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                a.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        );
                      }, childCount: albums.length),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// P1：详情页骨架屏。布局与 _DetailScaffold 的真实结构一一对应
// （沉浸头 + 播放全部行 + 曲目行），首屏加载时不再「转圈 → 内容
// 整页跳出来」。
class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // 头部：封面块 + 右侧两行标题
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 76, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const SkeletonBox(width: 118, height: 118, radius: 12),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: const [
                    SkeletonBox(height: 22, width: 180),
                    SizedBox(height: 10),
                    SkeletonBox(height: 14, width: 120),
                    SizedBox(height: 10),
                    SkeletonBox(height: 12, width: 90),
                  ],
                ),
              ),
            ],
          ),
        ),
        // 播放全部按钮行
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: SkeletonBox(height: 40, width: 168, radius: 20),
        ),
        const SizedBox(height: 8),
        // 曲目行：结构与 TrackTile 同高，骨架 6 行足够铺满首屏
        const SkeletonGroup(count: 6, height: 64),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// P2：详情页折叠头。用 LayoutBuilder 读当前布局高度反推滚动 offset，
/// 接 [scrollCollapseProgress] 得到 0..1 的折叠进度：头图内容随进度
/// 淡出并向下轻移，滚动到底时不与列表抢视线。
///
/// 标题刻意不在动效里：SliverAppBar 自带的 title 负责常驻标题，若再
/// 淡一次会在 pinned 状态下出现「先消失再出现」的闪跳。
class _CollapsingHeader extends StatelessWidget {
  final double expandedHeight;
  final ColorScheme scheme;
  final Widget child;
  const _CollapsingHeader({
    required this.expandedHeight,
    required this.scheme,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // SliverAppBar 收起时 flexibleSpace 的高度从 expandedHeight 一路缩到
    // toolbar 高度（kToolbarHeight + statusBar），差值即已滚出去的距离。
    final toolbarHeight = kToolbarHeight + MediaQuery.paddingOf(context).top;
    final scrollable = math.max(0.0, expandedHeight - toolbarHeight - 8);
    return LayoutBuilder(
      builder: (context, constraints) {
        final progress = scrollable <= 0
            ? 0.0
            : ((expandedHeight - constraints.maxHeight) / scrollable).clamp(
                0.0,
                1.0,
              );
        // 进度只用于「淡出 + 下沉」两件事，collapse 阈值取这个 scrollable
        // 距离本身，把 progress 归一化到同样的 0..1。
        final fade =
            1 -
            scrollCollapseProgress(
              offset: scrollable * progress,
              collapseDistance: scrollable,
            );
        return ColoredBox(
          color: scheme.surface,
          child: ShaderMask(
            // 收起时整块头图按进度淡出，底部再叠一层柔和过渡，避免硬切。
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Colors.white, Colors.white, Colors.transparent],
              stops: const [0.0, 0.72, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: Opacity(
              opacity: fade,
              child: Transform.translate(
                offset: Offset(0, 12 * progress),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [scheme.primaryContainer, scheme.surface],
                    ),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
