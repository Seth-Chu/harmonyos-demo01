/**
 * ResultSummary.ets —— 本轮结果摘要条（三态）
 * ① 有评估结果且零命中：「本轮无规则触发」（EX-03 语义，仅指"评估后无命中"）
 * ② 有评估结果且有命中：「命中 n 条规则 · m 台设备变化 · k 处冲突」
 * ③ 本次会话尚未评估（lastResult 不持久化，冷启动后即此态）：
 *    有历史日志 → 「已恢复上次状态 · 历史日志 N 条」；无历史日志 → 提示去评估
 *    避免出现「日志 6 条」却写「本轮无规则触发」的自相矛盾文案。
 */

@Component
export struct ResultSummary {
  @Prop hasResult: boolean = false;
  @Prop matchedCount: number = 0;
  @Prop changeCount: number = 0;
  @Prop conflictCount: number = 0;
  /** 历史日志条数（来自 AppState.records），用于区分「已恢复历史」与「尚未评估」 */
  @Prop recordCount: number = 0;

  private summaryText(): string {
    if (!this.hasResult) {
      if (this.recordCount > 0) {
        return '已恢复上次状态 · 历史日志 ' + this.recordCount.toString() + ' 条';
      }
      return '尚未评估 · 点击「执行一次评估」开始';
    }
    if (this.matchedCount === 0) {
      return '本轮无规则触发';
    }
    return '命中 ' + this.matchedCount.toString() + ' 条规则 · ' +
      this.changeCount.toString() + ' 台设备变化 · ' +
      this.conflictCount.toString() + ' 处冲突';
  }

  build() {
    Text(this.summaryText())
      .fontSize(14)
      .fontColor(this.hasResult && this.matchedCount > 0 ? '#333333' : '#888888')
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .backgroundColor(this.conflictCount > 0 ? '#FFF6E9' : '#F5F5F5')
      .borderRadius(10)
      .textAlign(TextAlign.Center)
  }
}
