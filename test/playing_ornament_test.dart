import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/widgets/playing_ornament.dart';

/// 柱子本体（_Bar 内的 Container）当前渲染高度
 double _barBodyHeight(WidgetTester tester, Key bar) {
  return tester
      .getSize(find.descendant(
        of: find.byKey(bar),
        matching: find.byType(Container),
      ))
      .height;
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF7ED957),
    )),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('播放中：柱子可见且持续起伏', (tester) async {
    await tester.pumpWidget(_host(const PlayingOrnament(
      playing: true,
      size: 44,
    )));
    const bar = Key('ornament-bar-1');
    expect(find.byKey(bar), findsOneWidget);
    // _Bar 外层 SizedBox 高度恒定（柱槽），真正起伏的是内部
    // Container（柱子本体）的高度，量它才对。
    final before = _barBodyHeight(tester, bar);
    await tester.pump(const Duration(milliseconds: 300));
    final after = _barBodyHeight(tester, bar);
    // 动画推进后柱子本体高度变化 → 证明在动
    expect(after, isNot(equals(before)));
  });

  testWidgets('暂停：柱子冻结在中间高度（不归零）', (tester) async {
    await tester.pumpWidget(_host(const PlayingOrnament(
      playing: false,
      size: 44,
    )));
    // animateTo(0.5) 默认走 controller.duration(1200ms)，
    // 先把动画跑到终态再断言。
    await tester.pump(const Duration(milliseconds: 1300));
    const bar = Key('ornament-bar-1');
    final t1 = _barBodyHeight(tester, bar);
    await tester.pump(const Duration(milliseconds: 600));
    final t2 = _barBodyHeight(tester, bar);
    expect(t2, equals(t1));
  });

  testWidgets('加载中：呼吸点而非柱子', (tester) async {
    await tester.pumpWidget(_host(const PlayingOrnament(
      playing: false,
      loading: true,
      size: 44,
    )));
    expect(find.byKey(const Key('ornament-bar-0')), findsNothing);
    expect(find.byType(Opacity), findsNWidgets(3));
    await tester.pump(const Duration(milliseconds: 100));
  });
}