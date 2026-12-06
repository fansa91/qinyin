import 'package:flutter/material.dart';

/// 沁音默认种子色：汽水系清新黄绿
const Color kDefaultSeed = Color(0xFF7ED957);

/// 全局字阶：以 M3 默认 TextTheme 为基线，按「拉开层级」收紧，
/// 而不是把字号整体调小——列表型信息界面靠对比度建立秩序，
/// 标题/正文/辅助三档必须一眼可分。
///
/// 收紧点：
/// - display/headline：本 App 无此类大标题场景，压到常规 title 尺寸，
///   避免偶发使用 display* 时出现「海报级」字号。
/// - titleLarge 27 → 22：页面大标题。原来与 titleMedium 只差 3px，
///   加上 weight 差异仍不够分层。
/// - titleMedium 16 → 15.5 + w600：区块标题（SectionHeader / 曲目名）。
///   音乐列表的歌名是阅读主轴，加粗后与辅助字差异明显。
/// - bodyMedium/large 不变（正文主轴），bodySmall 13.5 → 13。
/// - labelSmall 11 不变（角标）。
TextTheme _buildTextTheme(TextTheme base) {
  return base.copyWith(
    displayLarge: base.displayLarge?.copyWith(fontSize: 32),
    displayMedium: base.displayMedium?.copyWith(fontSize: 28),
    displaySmall: base.displaySmall?.copyWith(fontSize: 24),
    headlineLarge: base.headlineLarge?.copyWith(fontSize: 24),
    headlineMedium: base.headlineMedium?.copyWith(fontSize: 22),
    headlineSmall: base.headlineSmall?.copyWith(fontSize: 20),
    titleLarge: base.titleLarge?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    titleMedium: base.titleMedium?.copyWith(
      fontSize: 15.5,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.4),
    bodySmall: base.bodySmall?.copyWith(fontSize: 13),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}

/// 构建全局 M3 主题：只用 ColorScheme.fromSeed 生成令牌，
/// 不手搓颜色体系；组件样式尽量走 M3 默认。
ThemeData buildTheme({required Brightness brightness, Color? seedColor}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: seedColor ?? kDefaultSeed,
    brightness: brightness,
  );
  // 紧凑档（手机）按 0.97 略收：小屏像素密度高，同字号显得更大，
  // 略收后标题与正文的比例关系与桌面一致。
  final textTheme = _buildTextTheme(
    brightness == Brightness.dark
        ? Typography.whiteMountainView
        : Typography.blackMountainView,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelSmall?.copyWith(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerHigh,
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 0.5,
      space: 0,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
      // 与字阶同源：图标/标签跟随 titleMedium 的字重，菜单、复选
      // 框、开关不会比正文「轻」得突兀。
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
