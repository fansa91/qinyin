// TrackTile 交互/无障碍契约：
// - 当前曲目标识常驻（播放中律动、暂停静态音符）；
// - 曲目菜单有头部（歌名），收藏态由 Consumer 实时订阅；
// - 徽标给出可朗读语义标签。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qinyin/models/models.dart';
import 'package:qinyin/services/download_service.dart';
import 'package:qinyin/services/library_service.dart';
import 'package:qinyin/services/play_resolver.dart';
import 'package:qinyin/services/player_service.dart';
import 'package:qinyin/services/settings_service.dart';
import 'package:qinyin/widgets/track_badges.dart';
import 'package:qinyin/widgets/track_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 极简下载服务：本测不触发下载，只要 Provider 存在即可。
class _NoopDownloads extends DownloadService {
  _NoopDownloads(super.resolver, super.settings);
}

Widget _host({
  required Track track,
  required LibraryService library,
  required PlayerService player,
  required DownloadService downloads,
  required SettingsService settings,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<LibraryService>.value(value: library),
      ChangeNotifierProvider<PlayerService>.value(value: player),
      ChangeNotifierProvider<DownloadService>.value(value: downloads),
      ChangeNotifierProvider<SettingsService>.value(value: settings),
    ],
    child: MaterialApp(home: Scaffold(body: TrackTile(track: track))),
  );
}

Future<(SettingsService, LibraryService, PlayerService, DownloadService)>
    _createServices() async {
  SharedPreferences.setMockInitialValues({});
  final settings = SettingsService();
  await settings.init();
  final library = LibraryService();
  await library.init();
  final resolver = PlayResolver((id) async => SeoTrack(
        track: Track(id: id, name: '占位'),
        expireAt: 9999999999,
      ));
  final player = PlayerService(resolver, settings, library);
  final downloads = _NoopDownloads(resolver, settings);
  return (settings, library, player, downloads);
}

void main() {
  testWidgets('非当前曲：显示时长，无当前曲目标识', (tester) async {
    final (settings, library, player, downloads) = await _createServices();
    const track = Track(id: 'x1', name: '普通曲', durationMs: 200000);
    await tester.pumpWidget(_host(
        track: track,
        library: library,
        player: player,
        downloads: downloads,
        settings: settings));
    // 非当前曲不挂「正在播放/当前曲目」标识，回退展示时长
    final labels = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.semanticLabel)
        .whereType<String>();
    expect(labels, isNot(contains('当前曲目')));
    expect(labels, isNot(contains('正在播放')));
    expect(find.text('3:20'), findsOneWidget);
    player.dispose();
  });

  testWidgets('当前曲暂停：仍显示当前曲目标识（静态音符）', (tester) async {
    final (settings, library, player, downloads) = await _createServices();
    const track = Track(id: 'x2', name: '当前曲', durationMs: 200000);
    player.playQueue([track], 0);
    await tester.pumpWidget(_host(
        track: track,
        library: library,
        player: player,
        downloads: downloads,
        settings: settings));
    await tester.pump();
    // 播放/暂停两态都保留「当前曲目」标识（此处暂停态用静态音符）
    final labels = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.semanticLabel)
        .whereType<String>()
        .toList();
    expect(
      labels.any((l) => l == '当前曲目' || l == '正在播放'),
      isTrue,
      reason: '当前曲应始终带标识，实际：$labels',
    );
    player.dispose();
  });

  testWidgets('菜单含曲目头部（歌名），收藏态随服务实时更新', (tester) async {
    final (settings, library, player, downloads) = await _createServices();
    const track = Track(id: 'x3', name: '菜单曲', durationMs: 1000);
    await tester.pumpWidget(_host(
        track: track,
        library: library,
        player: player,
        downloads: downloads,
        settings: settings));

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    // 头部：列表行本体 + 菜单头部各一份歌名
    expect(find.text('菜单曲'), findsNWidgets(2));
    expect(find.text('收藏歌曲'), findsOneWidget);

    // 点击收藏 → 不关闭，菜单内实时变成「取消收藏」
    await tester.tap(find.text('收藏歌曲'));
    await tester.pumpAndSettle();
    expect(find.text('取消收藏'), findsOneWidget);
    expect(find.text('收藏歌曲'), findsNothing);
    player.dispose();
  });

  testWidgets('徽标语义：VIP 与音质各给可朗读标签', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          VipBadge(),
          QualityBadge(topQuality: 'lossless'),
        ]),
      ),
    ));
    expect(find.bySemanticsLabel('VIP 专享'), findsOneWidget);
    expect(find.bySemanticsLabel('无损音质'), findsOneWidget);
    handle.dispose();
  });
}
