import 'dart:async';

import 'package:flutter/material.dart';

/// 系统「减少动态效果」开关（无障碍）：为 true 时所有纯装饰动画都要
/// 退化为静态终态，只保留必要的状态切换。读取 [MediaQuery] 的
/// `disableAnimations`（iOS 辅助功能 / Android 动画时长设为 0 时由框架
/// 置位）。
///
/// 为什么统一从这里读：动画分散在 TapScale / StaggerIn / PlayingOrnament /
/// SkeletonBox 等多处，如果各自 `MediaQuery.of` 取，行为会漂移；收在一处
/// 既是单一事实来源，也便于测试时用一条 MediaQuery 覆盖全部。
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [TapScale] 的纯视觉变体：不带任何 onTap/onLongPress，只负责
/// 「按下 → 缩小」的反馈。用在 IconButton/InkWell 这类已经自带
/// 手势与 ink 的容器上，避免手势与 ink 叠加、也避免出现两个
/// 可点区域。
class PressIcon extends StatelessWidget {
  final Widget child;
  const PressIcon({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TapScale(child: child);
}

/// 全 App 滚动物理：默认 Bouncing（iOS 式橡皮筋），桌面/宽屏
/// 用 Clamping（贴边即停，更「原生」）。已显式声明 physics 的
/// ListView/CustomScrollView 不受影响——local 优先于 behavior。
ScrollPhysics scrollPhysicsFor(TargetPlatform platform) {
  switch (platform) {
    case TargetPlatform.iOS:
    case TargetPlatform.android:
      return const BouncingScrollPhysics();
    default:
      // 桌面/宽屏：不回弹，边缘粘滞
      return const ClampingScrollPhysics();
  }
}

class AppScrollBehavior extends ScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      scrollPhysicsFor(Theme.of(context).platform);
}

/// P2 交互层：滚动物理/滚动态 + 按压/进场反馈。
///
/// 设计口径：
/// - 不引第三方动画依赖，全部走 Flutter 自带 AnimationController /
///   Transform，包体零新增；
/// - 时长统一压在 120–180ms 区间（≤ 人对「即时」的感知阈值），
///   微交互是「顺手」不是「看动画」；
/// - 阻尼曲线统一用 `Curves.easeOutCubic`（起步快、收尾稳）。

/// 滚动态：把滚动位置映射为 AppBar 的折叠/升起程度。
/// 返回 0（停在顶部，完全展开）→ 1（已滚出 [collapseDistance]，
/// 完全折叠）。纯函数，便于单测。
double scrollCollapseProgress({
  required double offset,
  double collapseDistance = 80,
}) {
  if (collapseDistance <= 0) return 0;
  return (offset / collapseDistance).clamp(0, 1).toDouble();
}

/// 进场位移（列表行从下往上滑入用）：[t] 为进场进度 0→1，
/// t=0 时返回 [slideDistance]（下方，尚未就位），t=1 时归零
/// （落到最终位置）。纯函数可测。
///
/// 注意：这是**竖直向下为正**的起始偏移——[t]=0 时行从下方起步
/// 往上升，不是「先上移再落回」。
double scrollInSlide(double t, {double slideDistance = 6}) {
  return (1 - t.clamp(0, 1).toDouble()) * slideDistance;
}

/// 「按下缩小」：包一层手势，按下时子节点缩到 [pressedScale]，
/// 松开回弹。用于高频图标按钮（播放/暂停、上一首/下一首、收藏等），
/// 给「点到了」一个触觉级的视觉确认。
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  const TapScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.9,
  });

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
    reverseDuration: const Duration(milliseconds: 220),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setPressed(bool pressed) {
    if (pressed) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 减少动态效果：不做按压缩放，手势与命中区域原样保留，只去掉
    // 纯装饰的 Transform。
    if (reduceMotionOf(context)) {
      return GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        behavior: HitTestBehavior.translucent,
        child: widget.child,
      );
    }
    return Listener(
      // Listener 而不是 GestureDetector.onTapDown：指针状态变化与
      // 手势识别器解耦（不受 hit-test / arena 竞争影响），按下/松开
      // 必定同步触发——这是「按了有反应」的关键。
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      behavior: HitTestBehavior.translucent,
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        behavior: HitTestBehavior.translucent,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final scale = 1 - _controller.value * (1 - widget.pressedScale);
            return Transform.scale(scale: scale, child: child);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// 列表行/卡片进场：淡入 + 轻微上移。[index] 决定错峰延迟
/// （首屏前 8 行按 40ms 阶梯，第 9 行起封顶 240ms，避免长列表
/// 越往下越拖沓）。只跑一次（进场即销毁自身状态，不随重建重放）。
class StaggerIn extends StatefulWidget {
  final Widget child;
  final int index;
  const StaggerIn({super.key, required this.child, this.index = 0});

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index.clamp(0, 8)) * 40;
    // 一次性 Timer（不是 Future.delayed）：dispose 时能取消，否则
    // widget 卸载后回调触发会挂「Timer is still pending」。
    _delayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = reduceMotionOf(context);
    if (reduced && !_reduced) {
      // 进场动画只在依赖变化时首次拿到 MediaQuery，这里一次性把
      // 延迟/动画跳过，直接呈现终态（不透明、就位）。
      _delayTimer?.cancel();
      _controller.value = 1;
    }
    _reduced = reduced;
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotionOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // easeOut：起步快收尾稳，比 linear 少「机械感」
        final t = Curves.easeOut.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, scrollInSlide(t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
