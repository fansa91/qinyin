import 'package:flutter/material.dart';

import 'interactions.dart';

/// 骨架屏（P1 统一占位），替代裸 `CircularProgressIndicator` 撑内容区。
///
/// 口径：
/// - 不做外来 shimmer 依赖：靠 `AnimatedContainer` + `SizedBox` 抖动呼吸
///   （200ms 一次的极轻微亮度变化），成本几乎为零，也不引入新依赖；
/// - 底色统一取 `surfaceContainerHighest`，亮色块取 `surfaceContainerHigh`，
///   色阶来自 M3 已有的表面容器层级——不硬编码灰，深浅色自动适配；
/// - [SkeletonBox] 是原子件，圆角统一 8（与卡片/封面圆角同源）；
/// - [SkeletonList] 是「曲目列表」的整列占位（封面 + 两行文字），
///   命中详情页/搜索列表/推荐流的加载态；
/// - 全部替换的都是「先出内容、再刷数据」的场景：骨架先给出与真实
///   版式一致的轮廓，避免从一根转圈到满屏内容的跳变。
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double? height;
  final double radius;
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius = 8,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // 减少动态效果时由 build 直接返回静态盒子，控制器不必空转；
    // 依赖（MediaQuery）在首帧之前不可用，这里先按可动画启动，
    // 首帧后 didChangeDependencies 再决定停/跑。
    _controller.repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context)) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (reduceMotionOf(context)) {
      // 减少动态效果：静态底色，不做呼吸闪烁。骨架本身无信息，
      // 对读屏也应隐藏（ExcludeSemantics）。
      return ExcludeSemantics(
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            color: scheme.surfaceContainerHigh,
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // 呼吸范围压在 0.06 ~ 1.0：肉眼能看出「在动」，但不闪烁。
        final t = 0.06 + _controller.value * 0.94;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            color: Color.alphaBlend(
              scheme.surfaceContainerHigh.withValues(alpha: t),
              scheme.surfaceContainerHighest,
            ),
          ),
        );
      },
    );
  }
}

/// 曲目列表骨架：一行 = 48×48 封面 + 两行文字（title/subtitle 宽度
/// 按内容比例给，肉眼上不容易看出规律，减少「假」的感觉）。
class SkeletonTrackTile extends StatelessWidget {
  const SkeletonTrackTile({super.key});

  @override
  Widget build(BuildContext context) {
    // 骨架只是占位轮廓，文字内容尚未加载：整行对读屏透明，
    // 避免读到一堆无意义的空元素。
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: const [
            SkeletonBox(width: 48, height: 48),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 13, width: 160),
                  SizedBox(height: 8),
                  SkeletonBox(height: 11, width: 96),
                ],
              ),
            ),
            SizedBox(width: 12),
            SkeletonBox(width: 28, height: 28, radius: 14),
          ],
        ),
      ),
    );
  }
}

/// 列表骨架容器：把 [SkeletonTrackTile] 铺成 [count] 行。
class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 8});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (_, _) => const SkeletonTrackTile(),
      itemCount: count,
    );
  }
}

/// 通用骨架列：一等条目 + 二等条目成组，用于「卡片区 / 一排方块」。
class SkeletonGroup extends StatelessWidget {
  final int count;
  final double height;
  const SkeletonGroup({super.key, this.count = 3, this.height = 88});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 12),
              child: SkeletonBox(height: height, width: double.infinity),
            ),
        ],
      ),
    );
  }
}