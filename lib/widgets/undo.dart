import 'dart:async';

import 'package:flutter/material.dart';

/// 破坏性操作的统一反馈：一条带「撤销」的 SnackBar。
///
/// 设计口径：
/// - **只给真正丢了数据、且撤销成本低的操作用**。收藏/取消收藏、清空
///   播放历史这类「一点就回来」的动作不需要撤销条（再点一次就是撤销），
///   滥用会让 SnackBar 变成噪音；
/// - 调用方先执行删除、再把「怎么恢复」写成 [onUndo]。撤销是纯补偿，
///   不做事务回滚，因此 [onUndo] 必须是幂等且能独立成立的（例如按完整
///   快照恢复，而不是依赖删除时的中间态）；
/// - 时长 [duration] 默认 6s：读一句中文提示 + 判断要不要点，4s 偏紧，
///   10s 又会让下一条提示排队太久；
/// - 同一时刻只保留一条：新提示直接顶掉旧的（[ScaffoldMessenger]
///   默认的排队行为会让「删了 A、删了 B」出现两条滞后提示）。
void showUndoSnackBar(
  BuildContext context, {
  required String message,
  required Future<void> Function() onUndo,
  String undoLabel = '撤销',
  Duration duration = const Duration(seconds: 6),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: duration,
      action: SnackBarAction(
        label: undoLabel,
        onPressed: () => unawaited(onUndo()),
      ),
    ),
  );
}

/// 普通提示（无动作），与 [showUndoSnackBar] 同一入口，避免各处
/// 各写一遍 `ScaffoldMessenger.of(context).showSnackBar(...)` 的样板。
/// 与撤销条共用「顶掉上一条」的语义。
void showTipSnackBar(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(content: Text(message), duration: duration),
  );
}
