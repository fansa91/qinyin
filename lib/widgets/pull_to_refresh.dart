import 'package:flutter/material.dart';

/// 下拉刷新用的滚动物理：在全局物理（移动端 Bouncing / 桌面 Clamping）
/// 之上叠一层 [AlwaysScrollableScrollPhysics]。
///
/// 为什么必须叠：`RefreshIndicator` 靠「过度滚动」触发，内容比视口短
/// （空态、只有三首歌的歌单）时默认物理不允许过度滚动，下拉就完全
/// 没反应——用户会以为页面卡死。叠上之后短内容也能拉出刷新指示器，
/// 同时保留平台原本的回弹手感（`applyTo` 只接管「能不能滚」，不换曲线）。
ScrollPhysics refreshPhysicsFor(BuildContext context) {
  final base = ScrollConfiguration.of(context).getScrollPhysics(context);
  return const AlwaysScrollableScrollPhysics().applyTo(base);
}

/// 统一的下拉刷新包装：把页面内容包进 `RefreshIndicator`。
///
/// 口径：
/// - 只做「重新取一次当前页的数据」，不切页、不清空已有内容；
/// - [onRefresh] 抛错不再往外冒（页面各自的失败提示由调用方在内部
///   处理），这里兜住异常，保证指示器一定收起，不会卡在转圈态；
/// - 减少动效不影响它的可用性（`RefreshIndicator` 的进度是状态反馈，
///   不是装饰动画，不禁用）。
class AppRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;

  /// 与顶部 AppBar 的距离（沉浸头/滚动头部需要下移触发线）
  final double edgeOffset;

  const AppRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.edgeOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        try {
          await onRefresh();
        } catch (_) {
          // 失败提示由调用方给出；这里只保证指示器收起
        }
      },
      edgeOffset: edgeOffset,
      color: scheme.primary,
      backgroundColor: scheme.surfaceContainerHigh,
      child: child,
    );
  }
}

/// 「内容不满一屏」时的填充容器：把 [child]（通常是 [EmptyState] 或
/// 一段说明）撑满可视高度并居中，同时**仍然可滚动**。
///
/// 空态页如果不能滚动，下拉刷新在这个页面上就等于不存在；包一层之后
/// 空态与有内容时的手势一致，用户不必猜「这页能不能拉」。
class ScrollableFill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ScrollableFill({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: refreshPhysicsFor(context),
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}
