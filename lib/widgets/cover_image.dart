import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';

/// 封面图（列表用 webp 小图变体，详情用原图）
///
/// [a11yLabel]：可选的读屏标签（通常传「歌名 封面」）。为 null 时
/// 封面作为纯装饰对读屏透明（ExcludeSemantics）——大量列表里逐张
/// 朗读封面会淹没真正有用的标题/歌手信息。
class CoverImage extends StatelessWidget {
  final CoverArt? cover;
  final double? width;
  final double? height;
  final double radius;
  final bool small;
  final String? a11yLabel;

  const CoverImage({
    super.key,
    required this.cover,
    this.width,
    this.height,
    this.radius = 8,
    this.small = true,
    this.a11yLabel,
  });

  @override
  Widget build(BuildContext context) {
    final url = cover?.url(webp: small);
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      child: Icon(
        Icons.music_note,
        color: scheme.onSurfaceVariant,
        semanticLabel: null,
      ),
    );
    final Widget image;
    if (url == null || url.isEmpty) {
      image = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(width: width, height: height, child: placeholder),
      );
    } else {
      image = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CachedNetworkImage(
          imageUrl: url,
          width: width,
          height: height,
          fit: BoxFit.cover,
          placeholder: (_, _) => placeholder,
          errorWidget: (_, _, _) => placeholder,
        ),
      );
    }
    final label = a11yLabel;
    if (label == null) return ExcludeSemantics(child: image);
    return Semantics(image: true, label: label, child: image);
  }
}
