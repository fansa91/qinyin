import 'package:flutter/material.dart';

import 'interactions.dart';

/// 封面右下角的「正在播放」角标：三根柱子做音量律动。
///
/// 为什么不用等化器图标：图标是静态的，表达不了「正在播」与
/// 「已暂停」的区别；柱子的高低起伏是唯一能在 44px 尺度上被
/// 余光捕捉的播放信号。暂停时柱子冻结在中间高度（不归零），
/// 这样「暂停」读作「停住」而不是「消失了」。
/// 加载中退化为三个呼吸的点，避免与播放动效混淆。
class PlayingOrnament extends StatefulWidget {
  final bool playing;
  final bool loading;

  /// 角标整体尺寸；内部柱高/间距按此比例缩放。
  final double size;
  const PlayingOrnament({
    super.key,
    required this.playing,
    this.loading = false,
    this.size = 18,
  });

  @override
  State<PlayingOrnament> createState() => _PlayingOrnamentState();
}

class _PlayingOrnamentState extends State<PlayingOrnament>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    // 1.2s 一层：呼吸节奏接近音乐节拍区间，快了显焦躁
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PlayingOrnament old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing || old.loading != widget.loading) {
      _sync();
    }
  }

  void _sync() {
    if (widget.playing && !widget.loading) {
      _controller.repeat();
    } else {
      // 暂停：停在 0.5（各柱中间高度），不回零
      _controller.stop();
      _controller.animateTo(0.5);
    }
  }

  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = reduceMotionOf(context);
    if (_reduced) {
      // 减少动态效果：定格在中间高度，不再循环起伏。
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _sync();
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
    final barWidth = widget.size * 0.18;
    final gap = widget.size * 0.12;
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(widget.size * 0.28),
      ),
      child: Center(
        child: widget.loading
            ? _BreathingDots(size: widget.size * 0.5, still: _reduced)
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: gap / 2),
                          // key 供测试定位柱子；业务代码不依赖它
                          key: ValueKey('ornament-bar-$i'),
                          child: _Bar(
                            width: barWidth,
                            height: widget.size * 0.5,
                            color: scheme.primary,
                            t: _controller.value,
                            index: i,
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// 单根柱子：用 [t]（0→1 循环）与 index 做相位偏移，避免三根同步齐刷
class _Bar extends StatelessWidget {
  final double width;
  final double height;
  final Color color;
  final double t;
  final int index;
  const _Bar({
    required this.width,
    required this.height,
    required this.color,
    required this.t,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    // 每根柱子相位差 1/3，幅度也不同 → 节奏感而非整齐闪灯
    final phase = (t + index / 3) % 1.0;
    final wave = _triangle(phase);
    final amp = switch (index) {
      0 => 0.55,
      1 => 1.0,
      _ => 0.75,
    };
    // 最低 25% 高度：暂停冻结时仍有可见形体，不会「消失」
    final h = height * (0.25 + 0.75 * amp * wave);
    return SizedBox(
      width: width,
      height: height,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: width,
          height: h,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(width / 2),
          ),
        ),
      ),
    );
  }

  /// 三角波 0→1→0：柱子的升/降是线性的，比正弦更「硬」，更像电平表
  double _triangle(double phase) {
    return phase < 0.5 ? phase * 2 : (1 - phase) * 2;
  }
}

/// 加载中的三个呼吸点：透明度错峰起伏，与柱子的「上下」区别明显
class _BreathingDots extends StatefulWidget {
  final double size;
  final bool still;
  const _BreathingDots({required this.size, this.still = false});

  @override
  State<_BreathingDots> createState() => _BreathingDotsState();
}

class _BreathingDotsState extends State<_BreathingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (!widget.still) _controller.repeat();
  }

  @override
  void didUpdateWidget(_BreathingDots old) {
    super.didUpdateWidget(old);
    if (widget.still) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: widget.size * 0.09),
                child: Opacity(
                  // still：三点同亮度（不再错峰闪烁）
                  opacity: widget.still
                      ? 0.7
                      : _dotOpacity(_controller.value, i),
                  child: Container(
                    width: widget.size * 0.14,
                    height: widget.size * 0.14,
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  double _dotOpacity(double t, int index) {
    final phase = (t + index / 3) % 1.0;
    return 0.3 + 0.7 * (phase < 0.5 ? phase * 2 : (1 - phase) * 2);
  }
}