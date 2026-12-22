/**
 * Feedback.ets —— 全局加载态 / Toast 的统一封装
 *
 * 布局策略（修 T05a 的 Toast 遮挡问题）：
 *   外层固定预留 52vp 高度，气泡在其中垂直居中。
 *   这样 Toast 出现/消失都不会挤压上方滚动区，也不会遮挡底部主按钮与页签栏；
 *   代价是常驻一条窄空白，换取「零回流、零遮挡」的稳定表现。
 */

@Component
export struct Feedback {
  @Prop loading: boolean = false;
  @Prop message: string = '';

  build() {
    Column() {
      if (this.loading) {
        Row({ space: 8 }) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(Color.White)
          Text('处理中…')
            .fontSize(14)
            .fontColor(Color.White)
        }
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .backgroundColor('#CC000000')
        .borderRadius(20)
      } else if (this.message.length > 0) {
        Text(this.message)
          .fontSize(14)
          .fontColor(Color.White)
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .backgroundColor('#CC000000')
          .borderRadius(20)
          .textAlign(TextAlign.Center)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 16 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
