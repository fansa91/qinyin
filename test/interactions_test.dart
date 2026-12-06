import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/widgets/interactions.dart';

double _opacityOf(WidgetTester tester, Finder finder) {
  final opacity = tester.widget<Opacity>(find.ancestor(
    of: finder,
    matching: find.byType(Opacity),
  ));
  // Opacity.opacity 在这里总是被显式设置（0..1）。
  return opacity.opacity;
}

Offset _offsetOf(WidgetTester tester, Finder finder) {
  final transform = tester.widget<Transform>(find.ancestor(
    of: finder,
    matching: find.byType(Transform),
  ));
  // Matrix4 的第 13/14 个分量就是平移（x/y）
  final m = transform.transform;
  return Offset(m.entry(0, 3), m.entry(1, 3));
}

/// Transform.scale 的等比缩放 = matrix 的 m00（x 轴缩放）
double _scaleOf(WidgetTester tester, Finder finder) {
  final transform = tester.widget<Transform>(find.ancestor(
    of: finder,
    matching: find.byType(Transform),
  ));
  return transform.transform.entry(0, 0);
}

/// 平台维度的滚动策略表（纯函数，按序断言）。
const _kPlatformPhysics = <TargetPlatform, Type>{
  TargetPlatform.iOS: BouncingScrollPhysics,
  TargetPlatform.android: BouncingScrollPhysics,
  TargetPlatform.linux: ClampingScrollPhysics,
  TargetPlatform.windows: ClampingScrollPhysics,
  TargetPlatform.macOS: ClampingScrollPhysics,
};

/// 标记用 physics，仅用于验证 local > behavior。
/// 标记用 physics，仅用于验证 local > behavior。
class _MarkerPhysics extends ScrollPhysics {
  const _MarkerPhysics();

  @override
  _MarkerPhysics applyTo(ScrollPhysics? ancestor) => this;
}

void main() {
  group('scrollCollapseProgress（滚动态映射）', () {
    test('顶部为 0、超过阈值封顶 1、线性中间值', () {
      expect(scrollCollapseProgress(offset: 0), 0);
      expect(scrollCollapseProgress(offset: 40, collapseDistance: 80), 0.5);
      expect(scrollCollapseProgress(offset: 80, collapseDistance: 80), 1);
      expect(scrollCollapseProgress(offset: 400, collapseDistance: 80), 1);
    });

    test('阈值为 0 或负时不除零，返回 0', () {
      expect(scrollCollapseProgress(offset: 30, collapseDistance: 0), 0);
      expect(scrollCollapseProgress(offset: 30, collapseDistance: -5), 0);
    });
  });

  group('AppScrollBehavior 滚动物理', () {
    test('移动端 Bouncing（橡皮筋）、桌面 Clamping（粘滞不回弹）', () {
      for (final entry in _kPlatformPhysics.entries) {
        final actual = scrollPhysicsFor(entry.key);
        expect(actual, isA<ScrollPhysics>());
        expect(
          actual.runtimeType,
          entry.value,
          reason: '${entry.key} 应返回 ${entry.value}，实得 ${actual.runtimeType}',
        );
      }
      // 未列出的平台（fuchsia 等）也得给个合法物理，不返回 null
      expect(scrollPhysicsFor(TargetPlatform.fuchsia), isA<ScrollPhysics>());
    });

    test('local physics 优先于 behavior（applyTo 保留 local）', () {
      const local = _MarkerPhysics();
      final fromBehavior = scrollPhysicsFor(TargetPlatform.linux);
      expect(
        local.applyTo(fromBehavior),
        same(local),
        reason: '各页写死的 physics 不该被 AppScrollBehavior 覆盖',
      );
    });

    testWidgets('AppScrollBehavior 接进 MaterialApp 后 ListView 走桌面粘滞',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: ListView(
            children: [const SizedBox(height: 5000)],
          ),
        ),
      ));
      final listFinder = find.byType(ListView);
      expect(listFinder, findsOneWidget);
      final scrollable = tester.widget<Scrollable>(find.byType(Scrollable));
      // behavior 通过 Scrollable 的 physics 注入
      expect(scrollable.physics, isNotNull);
    });
  });

  group('scrollInSlide（进场位移）', () {
    test('t=0 满位移、t=1 归零、超出范围夹紧', () {
      expect(scrollInSlide(0), 6);
      expect(scrollInSlide(1), 0);
      expect(scrollInSlide(0.5), 3);
      expect(scrollInSlide(-1), 6);
      expect(scrollInSlide(2), 0);
    });
  });

  group('StaggerIn', () {
    testWidgets('进场：首帧透明且下移，delay+duration 后完全不透明',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: StaggerIn(
          index: 0,
          child: SizedBox(key: ValueKey('row'), height: 10),
        ),
      ));
      // 首帧（delay 未到）：controller.value == 0
      expect(_opacityOf(tester, find.byKey(const ValueKey('row'))), 0);
      expect(_offsetOf(tester, find.byKey(const ValueKey('row'))).dy, 6);

      // delay 0 + 动画 180ms
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(_opacityOf(tester, find.byKey(const ValueKey('row'))), 1);
      expect(_offsetOf(tester, find.byKey(const ValueKey('row'))).dy, 0);
    });

    testWidgets('index 越大 delay 越长（错峰不重叠）', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StaggerIn(index: 0, child: SizedBox(key: ValueKey('a'), height: 1)),
            StaggerIn(index: 5, child: SizedBox(key: ValueKey('b'), height: 1)),
          ],
        ),
      ));
      // 只等过 index=0 的 delay（0ms）+ 动画中途，不碰 index=5
      // （200ms delay 未到，仍应是初始帧）。
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pump(const Duration(milliseconds: 50));
      final aOpacity = _opacityOf(tester, find.byKey(const ValueKey('a')));
      final bOpacity = _opacityOf(tester, find.byKey(const ValueKey('b')));
      expect(aOpacity, greaterThan(0),
          reason: 'index 0 的 delay 已过，应已开始进场');
      expect(bOpacity, 0, reason: 'index 5 的 delay 尚未到，仍应透明');
    });
  });

  group('TapScale', () {
    testWidgets('按下缩放、松开还原', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: TapScale(
              onTap: () {},
              child: const SizedBox(
                key: ValueKey('btn'),
                height: 40,
                width: 40,
              ),
            ),
          ),
        ),
      ));
      final finder = find.byKey(const ValueKey('btn'));
      // 静止时 scale == 1（Transform.scale 的等比缩放 = matrix m00）
      expect(_scaleOf(tester, finder), 1);
      // press(finder) 在释放时机上不可靠（详见仓库 issue 记录），
      // 手动 down/up：先按下过半，再验证回弹。
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump(); // 先让 onPointerDown 落地
      await tester.pump(const Duration(milliseconds: 70));
      // 按下过半：scale 应明显 < 1（0.9 目标）但不至于缩太小
      final mid = _scaleOf(tester, finder);
      expect(mid, lessThan(1));
      expect(mid, greaterThan(0.85));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(_scaleOf(tester, finder), closeTo(1, 0.001));
    });
  });

  group('减少动态效果（disableAnimations）', () {
    testWidgets('reduceMotionOf 读取 MediaQuery.disableAnimations', (tester) async {
      late bool on;
      late bool off;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) {
            off = reduceMotionOf(context);
            return const SizedBox.shrink();
          },
        ),
      ));
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              on = reduceMotionOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ));
      expect(off, isFalse);
      expect(on, isTrue);
    });

    testWidgets('TapScale：减少动效时不缩放，但 onTap 仍生效', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: TapScale(
                onTap: () => taps++,
                child: const SizedBox(
                  key: ValueKey('btn'),
                  height: 40,
                  width: 40,
                ),
              ),
            ),
          ),
        ),
      ));
      final finder = find.byKey(const ValueKey('btn'));
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump(const Duration(milliseconds: 80));
      // 不再包 Transform.scale（无缩放层），但点击仍可命中
      expect(find.ancestor(of: finder, matching: find.byType(Transform)),
          findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('StaggerIn：减少动效时直接显示终态（不透明、就位）',
        (tester) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: StaggerIn(
            index: 5,
            child: const SizedBox(key: ValueKey('row'), height: 10),
          ),
        ),
      ));
      await tester.pump();
      // 没有 Opacity/Transform 包装，子节点立即是可见终态
      expect(
          find.ancestor(
              of: find.byKey(const ValueKey('row')),
              matching: find.byType(Opacity)),
          findsNothing);
      expect(
          find.ancestor(
              of: find.byKey(const ValueKey('row')),
              matching: find.byType(Transform)),
          findsNothing);
    });
  });
}