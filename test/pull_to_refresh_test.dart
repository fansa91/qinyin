// 下拉刷新容器验收：
// 1) 内容不满一屏（空态）也能拉出刷新指示器 —— 这是最容易漏的分支，
//    默认物理下短内容根本不允许过度滚动，下拉完全没反应；
// 2) 内容超过一屏时同样能拉；
// 3) onRefresh 抛异常时指示器必须收起（不卡在转圈态），异常不冒泡。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/widgets/empty_state.dart';
import 'package:qinyin/widgets/pull_to_refresh.dart';

Widget host(Widget child) => MaterialApp(
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('ScrollableFill：空态撑满可视高度且可下拉', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(
      AppRefresh(
        onRefresh: () async => calls++,
        child: const ScrollableFill(
          child: EmptyState('空空如也', icon: Icons.inbox_outlined),
        ),
      ),
    ));

    expect(find.text('空空如也'), findsOneWidget);

    // 短内容也能过度滚动
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 260));
    await tester.pumpAndSettle();

    expect(calls, 1, reason: '空态下拉必须真的触发刷新');
  });

  testWidgets('ScrollableFill：内容高度填满可视区', (tester) async {
    await tester.pumpWidget(host(
      const ScrollableFill(child: Text('x')),
    ));
    final size = tester.getSize(find.byType(SingleChildScrollView));
    final viewport = tester.getSize(find.byType(Scaffold));
    expect(size.height, closeTo(viewport.height, 1.0),
        reason: '空态区域应撑满，否则下拉手势只能从一小块区域起手');
  });

  testWidgets('长列表也能下拉刷新', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(
      AppRefresh(
        onRefresh: () async => calls++,
        child: Builder(
          builder: (context) => ListView.builder(
            physics: refreshPhysicsFor(context),
            itemCount: 40,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('行$i')),
          ),
        ),
      ),
    ));
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('onRefresh 抛异常：指示器收起且不冒泡', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(
      AppRefresh(
        onRefresh: () async {
          calls++;
          throw StateError('网络挂了');
        },
        child: const ScrollableFill(child: Text('内容')),
      ),
    ));

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 260));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(tester.takeException(), isNull, reason: '异常被容器兜住');
    // RefreshIndicator 的进度圈不该还留在树上
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('refreshPhysicsFor：叠加 always-scrollable 但保留原物理', (tester) async {
    late ScrollPhysics physics;
    await tester.pumpWidget(host(
      Builder(builder: (context) {
        physics = refreshPhysicsFor(context);
        return const SizedBox();
      }),
    ));
    expect(physics, isA<AlwaysScrollableScrollPhysics>());
    expect(physics.parent, isNotNull,
        reason: '平台物理被 applyTo 挂在父级，回弹/钳制手感不被替换');
  });
}
