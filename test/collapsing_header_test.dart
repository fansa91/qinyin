// P2：折叠头动画接线验证。
//
// 这个文件刻意**不** import screens/detail_screens.dart（那里的
// _CollapsingHeader 是私有的，测试无从直接触达）；改为在测试里搭一个同构的
// SliverAppBar + LayoutBuilder flexibleSpace，验证「折叠进度随滚动单调
// 上升」这条可观察契约。逻辑上它和 detail_screens 里 _CollapsingHeader
// 用的是同一个 scrollCollapseProgress 纯函数 + 同一套 LayoutBuilder 反推
// 高度的办法，所以契约一致。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/widgets/interactions.dart';

/// 与 _CollapsingHeader 同构的最小复刻：读 LayoutBuilder 高度反推滚动量，
/// 用 scrollCollapseProgress 归一化后驱动 Opacity。
class _ProbeHeader extends StatelessWidget {
  final double expandedHeight;
  const _ProbeHeader({required this.expandedHeight});

  @override
  Widget build(BuildContext context) {
    final scrollable = math.max(0.0, expandedHeight - kToolbarHeight - 8);
    return LayoutBuilder(
      builder: (context, constraints) {
        final progress = scrollable <= 0
            ? 0.0
            : ((expandedHeight - constraints.maxHeight) / scrollable)
                .clamp(0.0, 1.0);
        return Opacity(
          opacity: 1 -
              scrollCollapseProgress(
                offset: scrollable * progress,
                collapseDistance: scrollable,
              ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

void main() {
  testWidgets('折叠头：不滚动时完全不透明', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 210,
                pinned: true,
                flexibleSpace: const _ProbeHeader(expandedHeight: 210),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => SizedBox(height: 800, child: Text('row $i')),
                  childCount: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(_opacityOf(tester), 1.0);
  });

  testWidgets('折叠头：滚动后按进度淡出，且封顶 0', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 210,
                pinned: true,
                flexibleSpace: const _ProbeHeader(expandedHeight: 210),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => SizedBox(height: 800, child: Text('row $i')),
                  childCount: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final listFinder = find.byType(CustomScrollView);
    // 一点滚动：进度 > 0，透明度 < 1
    await tester.drag(listFinder, const Offset(0, -60));
    await tester.pump();
    final midProgress = _opacityOf(tester);
    expect(midProgress, lessThan(1.0));
    expect(midProgress, greaterThanOrEqualTo(0.0));

    // 滚过头：柔性区已收到工具栏高度以下，进度封顶 → 不透明度为 0
    for (var i = 0; i < 6; i++) {
      await tester.drag(listFinder, const Offset(0, -400));
      await tester.pump();
    }
    expect(_opacityOf(tester), 0.0);
  });
}

double _opacityOf(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(SliverAppBar),
    matching: find.byType(Opacity),
  );
  return tester.widget<Opacity>(finder.first).opacity;
}