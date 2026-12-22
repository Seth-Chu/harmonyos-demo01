/**
 * DeviceCard.ets —— 设备状态卡（看板 2×2 网格单元）
 * 状态色统一：关(OFF/CLOSED)=灰、运行=绿、冲突=橙。
 * 手动控制入口（P1）：点击「调整」按设备枚举循环切换，回调父组件交给 ViewModel。
 */

import { DEVICE_CATALOG, DeviceSpec, isValidDeviceId } from '../model/Models';

@Component
export struct DeviceCard {
  @Prop deviceId: string = '';
  @Prop label: string = '';
  @Prop state: string = 'OFF';
  @Prop conflict: boolean = false;
  onManual: (deviceId: string, targetState: string) => void =
    (deviceId: string, targetState: string): void => {};

  /** 关=灰 / 运行=绿 / 冲突=橙 */
  private stateColor(): string {
    if (this.conflict) {
      return '#FF9500';
    }
    if (this.state === 'OFF' || this.state === 'CLOSED') {
      return '#9E9E9E';
    }
    return '#34C759';
  }

  /** 按设备枚举循环取下一个状态（P1 手动控制）。 */
  private nextState(): string {
    if (!isValidDeviceId(this.deviceId)) {
      return this.state;
    }
    const spec: DeviceSpec = DEVICE_CATALOG[this.deviceId];
    const idx: number = spec.states.indexOf(this.state);
    const nextIdx: number = idx < 0 ? 0 : (idx + 1) % spec.states.length;
    return spec.states[nextIdx];
  }

  build() {
    Column({ space: 6 }) {
      Text(this.label)
        .fontSize(15)
        .fontColor('#333333')

      Text(this.state)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.stateColor())

      if (this.conflict) {
        Text('冲突')
          .fontSize(11)
          .fontColor(Color.White)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .backgroundColor('#FF9500')
          .borderRadius(8)
      }

      Button('调整')
        .fontSize(12)
        .height(26)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#F0F0F0')
        .fontColor('#333333')
        .onClick(() => {
          this.onManual(this.deviceId, this.nextState());
        })
    }
    .width('100%')
    .height('100%')
    .padding(10)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .border({ width: 2, color: this.conflict ? '#FF9500' : '#EFEFEF' })
  }
}
