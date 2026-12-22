/**
 * RuleRow.ets —— 规则列表行
 * 展示：规则名 + 条件表达式 + 动作摘要 + 优先级徽标 + 启停 Switch。
 * 条件/动作文本由父组件按 Models 的字段渲染后传入，组件只负责展示与回调。
 */

@Component
export struct RuleRow {
  @Prop ruleId: string = '';
  @Prop ruleName: string = '';
  @Prop conditionText: string = '';
  @Prop actionText: string = '';
  @Prop priority: number = 0;
  /** 注意：不能命名为 enabled —— 会与 CustomComponent 内置 .enabled() 属性冲突。 */
  @Prop ruleEnabled: boolean = true;

  onToggle: (ruleId: string, enabled: boolean) => void =
    (ruleId: string, enabled: boolean): void => {};

  build() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text(this.ruleName)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')
          .layoutWeight(1)

        Text('P' + this.priority.toString())
          .fontSize(11)
          .fontColor(Color.White)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .backgroundColor('#5856D6')
          .borderRadius(8)

        Toggle({ type: ToggleType.Switch, isOn: this.ruleEnabled })
          .onChange((isOn: boolean) => {
            this.onToggle(this.ruleId, isOn);
          })
      }
      .width('100%')

      Text('条件：' + this.conditionText)
        .fontSize(13)
        .fontColor('#666666')
        .width('100%')

      Text('动作：' + this.actionText)
        .fontSize(13)
        .fontColor('#666666')
        .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .opacity(this.ruleEnabled ? 1.0 : 0.55)
  }
}
