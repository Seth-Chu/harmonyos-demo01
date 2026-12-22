/**
 * EnvSlider.ets —— 环境滑杆（名称 / 单位 / 实时值 / 范围）
 *
 * 硬要求：拖动过程只更新本地显示值（不写盘、不评估）；
 *        仅在 SliderChangeMode 为 End（松手）或 Click（点击轨道）时通过 onCommit 交给 ViewModel（B6）。
 *        本 SDK 的 SliderAttribute 无 onChangeEnd，故用 onChange 的 mode 位判定。
 * 步长：由父组件按 ENV_CATALOG 的 step 传入（温度/湿度 1、照度 50，PRD 7.2）。
 *        step 只影响拖动吸附粒度，绑定 value 仍精确显示（场景 A 照度 120 可原样呈现）。
 */

@Component
export struct EnvSlider {
  @Prop label: string = '';
  @Prop unit: string = '';
  @Prop min: number = 0;
  @Prop max: number = 100;
  /** 拖动吸附步长：温度/湿度 1，照度 50 */
  @Prop step: number = 1;
  /** 来自父组件的权威值（ViewModel 状态），变化时同步到本地显示 */
  @Prop @Watch('onExternalValueChanged') value: number = 0;

  /** 拖动过程中的本地显示值 */
  @State localValue: number = 0;

  onCommit: (value: number) => void = (value: number): void => {};

  aboutToAppear(): void {
    this.localValue = this.value;
  }

  onExternalValueChanged(): void {
    this.localValue = this.value;
  }

  build() {
    Column({ space: 4 }) {
      Row() {
        Text(this.label)
          .fontSize(15)
          .fontColor('#333333')
        Blank()
        Text(this.localValue.toString() + ' ' + this.unit)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#007AFF')
      }
      .width('100%')

      Slider({
        value: this.localValue,
        min: this.min,
        max: this.max,
        step: this.step,
        style: SliderStyle.OutSet
      })
        .width('100%')
        .blockColor('#007AFF')
        .selectedColor('#007AFF')
        // 本 SDK 的 SliderAttribute 无 onChangeEnd，改用 onChange 的模式位判定：
        // Begin/Moving 只更新本地显示（拖动过程中不写盘、不评估）；
        // End（松手）/ Click（点击轨道）才提交给 ViewModel —— 符合「仅松手提交」的硬要求。
        .onChange((value: number, mode: SliderChangeMode) => {
          this.localValue = value;
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
            this.onCommit(value);
          }
        })

      Row() {
        Text(this.min.toString())
          .fontSize(11)
          .fontColor('#999999')
        Blank()
        Text(this.max.toString())
          .fontSize(11)
          .fontColor('#999999')
      }
      .width('100%')
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }
}
