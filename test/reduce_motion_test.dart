// 减少动态效果（无障碍）落地验证：
// 系统开启「减少动态效果」时，装饰性动画退化为静态终态：
// 播放柱定格、骨架不闪烁、进场不错峰。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/widgets/playing_ornament.dart';
import 'package:qinyin/widgets/skeleton.dart';

Widget _reduced(Widget child) => MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    );

double _barHeight(WidgetTester tester, Key bar) => tester
    .getSize(find.descendant(
      of: find.byKey(bar),
      matching: find.byType(Container),
    ))
    .height;

void main() {
  testWidgets('减少动效：播放柱定格（两次采样高度一致）', (tester) async {
    await tester.pumpWidget(_reduced(const PlayingOrnament(
      playing: true,
      size: 44,
    )));
    const bar = Key('ornament-bar-1');
    final t1 = _barHeight(tester, bar);
    await tester.pump(const Duration(milliseconds: 500));
    final t2 = _barHeight(tester, bar);
    expect(t2, equals(t1), reason: '减少动效时不应继续起伏');
  });

  testWidgets('减少动效：骨架为静态底色（无 AnimatedBuilder 循环）',
      (tester) async {
    await tester.pumpWidget(_reduced(const SkeletonBox(width: 80, height: 12)));
    // 直接渲染静态 Container，无 AnimatedBuilder 包装
    expect(
      find.descendant(
        of: find.byType(SkeletonBox),
        matching: find.byType(AnimatedBuilder),
      ),
      findsNothing,
    );
  });
}
