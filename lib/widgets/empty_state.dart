import 'package:flutter/material.dart';

/// 统一空态：整个 App 的空态都从这里出，不再散落裸 `Text('暂无…')`。
///
/// 口径（P1 定下的统一规范）：
/// - 图标走主题的 `surfaceContainerHighest` 圆形容器 + `onSurfaceVariant`
///   描边图标，弱化处理，不作为视觉焦点；
/// - 主文案 `titleSmall` + 副文案 `bodySmall`（均用 onSurfaceVariant），
///   空态是「告知」不是「警示」；
/// - 可选动作（例如「重试」「去我的新建」）以 FilledButton.tonal 承接，
///   不盖过空态本身；
/// - 内边距统一 24，最大限宽 320 居中，宽屏下不会拉成一条长文案。
class EmptyState extends StatelessWidget {
  final String message;
  final String? hint;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? action;

  const EmptyState(
    this.message, {
    super.key,
    this.hint,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final iconData = icon ?? Icons.inbox_outlined;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, size: 30, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: 6),
                Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: 20),
                action!,
              ] else if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                FilledButton.tonal(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}