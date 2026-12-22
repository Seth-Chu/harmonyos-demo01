/**
 * LogRow.ets —— 执行日志行
 * 展示：时间 / 场景 / 命中数 / 设备变化数 / 冲突数；冲突条目（conflictCount>0）高亮为橙色。
 */

@Component
export struct LogRow {
  @Prop timeText: string = '';
  @Prop sceneText: string = '';
  @Prop matchedCount: number = 0;
  @Prop changeCount: number = 0;
  @Prop conflictCount: number = 0;

  private accentColor(): string {
    return this.conflictCount > 0 ? '#FF9500' : '#333333';
  }

  build() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text(this.timeText)
          .fontSize(14)
          .fontColor(this.accentColor())
          .fontWeight(FontWeight.Medium)
        Text('场景 ' + this.sceneText)
          .fontSize(12)
          .fontColor('#888888')
        Blank()
        if (this.conflictCount > 0) {
          Text('冲突 ' + this.conflictCount.toString())
            .fontSize(11)
            .fontColor(Color.White)
            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
            .backgroundColor('#FF9500')
            .borderRadius(8)
        }
      }
      .width('100%')

      Text('命中 ' + this.matchedCount.toString() + ' 条 · 设备变化 ' +
        this.changeCount.toString() + ' 台 · 冲突 ' + this.conflictCount.toString() + ' 处')
        .fontSize(13)
        .fontColor('#666666')
        .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor(this.conflictCount > 0 ? '#FFF6E9' : '#FFFFFF')
    .borderRadius(12)
    .border({ width: 1, color: this.conflictCount > 0 ? '#FFD9A0' : '#EFEFEF' })
  }
}
