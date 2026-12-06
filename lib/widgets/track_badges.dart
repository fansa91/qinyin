import 'package:flutter/material.dart';

import '../models/models.dart';

/// 歌曲列表行徽标（TrackTile 统一使用，歌单详情/首页/搜索/电台等各处一致）：
/// [VipBadge] 付费/VIP 曲目；[QualityBadge] 该曲数据可得的最高音质档。

/// 歌手 · 专辑拼行文案（各播放面曲目信息区统一口径，用户定版）：
/// 专辑名不再独占一行，与歌手名拼成同一行「歌手 · 专辑」呈现；
/// 专辑名缺失时只剩歌手名，不留分隔符与空白；两者皆空则空串。
String artistAlbumText(Track track) => [
      if (track.artistNames.isNotEmpty) track.artistNames,
      if (track.albumName.isNotEmpty) track.albumName,
    ].join(' · ');

/// 音质档 → 徽标文案（官方口径：无损 / 臻品=highest / 高清=higher / 标准=medium）
String? qualityBadgeLabel(String topQuality) => switch (topQuality) {
      'lossless' => '无损',
      'highest' => '臻品',
      'higher' => '高清',
      'medium' => '标准',
      _ => null,
    };

/// 微徽标字号：故意固定、不跟随系统字体缩放——它是 4px 圆角小
/// 药丸里的几何标签（VIP / 无损），随字号放大会撑破容器、在行内
/// 抢标题的主次。其余属性（字距/行高/字重）仍从主题 labelSmall
/// 派生，保证与全 App 字体一致。
const double _kBadgeFontSize = 9;

class VipBadge extends StatelessWidget {
  const VipBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: 'VIP 专享',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: scheme.tertiaryContainer,
          borderRadius: BorderRadius.circular(4),
        ),
        child: ExcludeSemantics(
          child: Text(
            'VIP',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: _kBadgeFontSize,
              fontWeight: FontWeight.w800,
              color: scheme.onTertiaryContainer,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class QualityBadge extends StatelessWidget {
  final String topQuality;
  const QualityBadge({super.key, required this.topQuality});

  @override
  Widget build(BuildContext context) {
    final label = qualityBadgeLabel(topQuality);
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: '$label音质',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.primary.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: ExcludeSemantics(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: _kBadgeFontSize,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
