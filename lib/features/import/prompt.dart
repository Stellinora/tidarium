import '../owners/model/owner.dart';

/// OCR 提示词：尽量短，减少输入 token 与生成时的额外解释。
String buildOcrPrompt() {
  return '逐行转录图片中的文字，保留换行与数字，看不清写 □。'
      '只输出文字，不要解释。';
}

/// 单段式提示词：视觉模型一次调用同时完成读图与结构化，
/// 比「先 OCR 再抽取」少一次往返。
String buildVisionExtractPrompt({
  required DateTime today,
  required String profileName,
  required List<Owner> owners,
}) {
  final todayText = _formatDay(today);
  return '''
读取图片中的校园通知或作业要求，整理成待办，只输出 JSON。

今天是 $todayText（${_weekdayText(today)}），当前课表：$profileName。

可用归属（ownerId 只能从这里选，选不到填 null，不许编造）：
${_ownerLines(owners)}

输出格式：
{"items":[{"title":"","ownerId":null,"dueAt":null,"materials":[],"source":"","confidence":0.0}]}

${_extractionRules(todayText)}
6. 图片里可能有多条通知，也可能只是聊天、课表或无关截图：只提取明确出现的待办，看不清的不要猜。
7. 不要解释、不要代码块，直接输出一个 JSON 对象。
''';
}

/// 抽取提示词：把归属清单交给模型，要求只返回标准 JSON。
String buildExtractPrompt({
  required String text,
  required DateTime today,
  required String profileName,
  required List<Owner> owners,
}) {
  final todayText = _formatDay(today);
  return '''
把下面的校园通知整理成待办，只输出 JSON。

今天是 $todayText（${_weekdayText(today)}），当前课表：$profileName。

可用归属（ownerId 只能从这里选，选不到填 null，不许编造）：
${_ownerLines(owners)}

通知原文：
"""
$text
"""

输出格式：
{"items":[{"title":"","ownerId":null,"dueAt":null,"materials":[],"source":"","confidence":0.0}]}

${_extractionRules(todayText)}
''';
}

String _formatDay(DateTime day) {
  return '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

String _weekdayText(DateTime day) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '周${weekdays[day.weekday - 1]}';
}

String _ownerLines(List<Owner> owners) {
  if (owners.isEmpty) return '（无可用归属，ownerId 一律填 null）';
  return owners
      .map(
        (owner) => owner.isOnlineCourse
            ? '{"id":"${owner.id}","name":"${owner.name}",'
                  '"kind":"${owner.kind.name}","platform":"${owner.platform?.name ?? ''}"}'
            : '{"id":"${owner.id}","name":"${owner.name}",'
                  '"kind":"${owner.kind.name}"}',
      )
      .join('\n');
}

String _extractionRules(String todayText) {
  return '''规则：
1. 只提取明确出现的事项，不要编造。
2. dueAt 写成 YYYY-MM-DDTHH:mm:ss；没写时刻按当天 23:59:00。
   - 「11月20日」「11月20日前」→ 当年的 11-20T23:59:00
   - 「明天」「后天」「本周五」→ 以今天 $todayText 为基准换算
   - 「第13-14周」无法换算 → 填 null
   - 原文完全没提时间 → 填 null，不要猜
3. 一条通知有多个事项时拆成多条。
4. title 去掉时间与客套话，不超过 20 字。
5. 反例：原文没写时间却填了今天 23:59 —— 错，应填 null。
''';
}
