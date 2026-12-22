/**
 * DashboardPage.ets —— ① 联动看板（真实业务页）
 * 顶部 2×2 设备状态卡 → 中部 3 条环境滑杆 → 底部「执行一次评估」+ 结果摘要。
 * 全部数据经 AppContext 取得唯一 ViewModel 单例后读写（SSOT），不含任何本地业务状态副本。
 */

import {
  AppState,
  DEVICE_CATALOG,
  DeviceSpec,
  ENV_CATALOG,
  EnvField,
  EnvSpec,
  EvaluationResult,
  ExecutionRecord,
  LogEntry
} from '../model/Models';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';
import { DeviceCard } from '../components/DeviceCard';
import { EnvSlider } from '../components/EnvSlider';
import { Feedback } from '../components/Feedback';
import { ResultSummary } from '../components/ResultSummary';

@Component
export struct DashboardPage {
  @State lightState: string = 'OFF';
  @State fanState: string = 'OFF';
  @State acState: string = 'OFF';
  @State curtainState: string = 'CLOSED';

  @State temperature: number = 26;
  @State humidity: number = 55;
  @State illuminance: number = 300;

  @State hasResult: boolean = false;
  @State matchedCount: number = 0;
  @State changeCount: number = 0;
  @State conflictCount: number = 0;
  /** 形如 '|ac|fan|'，用于设备卡橙色冲突高亮 */
  @State conflictDeviceIds: string = '|';
  /** 历史日志条数：用于在『本次会话尚未评估』时提示已恢复的历史 */
  @State historyCount: number = 0;

  @State evaluating: boolean = false;
  @State toastMessage: string = '';

  private deviceIds: string[] = ['light', 'fan', 'ac', 'curtain'];

  aboutToAppear(): void {
    this.syncFromModel();
  }

  /** 从 ViewModel 拉取权威状态刷新视图。 */
  syncFromModel(): void {
    if (!hasViewModel()) {
      return;
    }
    const vm = getViewModel();
    const state: AppState = vm.getState();
    this.lightState = state.devices['light'];
    this.fanState = state.devices['fan'];
    this.acState = state.devices['ac'];
    this.curtainState = state.devices['curtain'];
    this.temperature = state.environment.temperature;
    this.humidity = state.environment.humidity;
    this.illuminance = state.environment.illuminance;

    const last: EvaluationResult = vm.getLastResult();
    const record: ExecutionRecord = last.record;
    this.hasResult = record.entries.length > 0 || last.matchedRuleIds.length > 0;
    this.matchedCount = last.matchedRuleIds.length;
    this.changeCount = record.deviceChanges.length;
    this.conflictCount = record.conflictCount;
    this.historyCount = state.records.length;

    let flags: string = '|';
    for (let i = 0; i < record.entries.length; i++) {
      const entry: LogEntry = record.entries[i];
      if (entry.status === 'SUPPRESSED' && flags.indexOf('|' + entry.deviceId + '|') < 0) {
        flags = flags + entry.deviceId + '|';
      }
    }
    this.conflictDeviceIds = flags;
  }

  private deviceStateOf(deviceId: string): string {
    if (deviceId === 'light') {
      return this.lightState;
    }
    if (deviceId === 'fan') {
      return this.fanState;
    }
    if (deviceId === 'ac') {
      return this.acState;
    }
    return this.curtainState;
  }

  private deviceLabelOf(deviceId: string): string {
    const spec: DeviceSpec = DEVICE_CATALOG[deviceId];
    return spec.label;
  }

  private isConflictDevice(deviceId: string): boolean {
    return this.conflictDeviceIds.indexOf('|' + deviceId + '|') >= 0;
  }

  /** 环境量程/单位统一取自 Models 的 ENV_CATALOG，避免页面内重复写死。 */
  private envSpec(field: string): EnvSpec {
    return ENV_CATALOG[field];
  }

  private showToast(message: string): void {
    this.toastMessage = message;
    setTimeout((): void => {
      this.toastMessage = '';
    }, 2600);
  }

  /** 手动控制（P1）：只改设备态，不产生执行记录。 */
  private handleManualDevice(deviceId: string, targetState: string): void {
    if (!hasViewModel()) {
      return;
    }
    getViewModel().setManualDevice(deviceId, targetState);
    this.syncFromModel();
  }

  /** 环境滑杆提交（仅 onChangeEnd 触发）。 */
  private commitEnv(field: EnvField, value: number): void {
    if (!hasViewModel()) {
      return;
    }
    getViewModel().onEnvChange(field, value);
    this.syncFromModel();
  }

  /** 执行一次评估：await VM → 刷新设备卡 → Toast 摘要。 */
  private async handleEvaluate(): Promise<void> {
    if (!hasViewModel() || this.evaluating) {
      return;
    }
    this.evaluating = true;
    try {
      await getViewModel().runEvaluation();
      this.syncFromModel();
      const last: EvaluationResult = getViewModel().getLastResult();
      if (last.rejected) {
        this.showToast('环境数据非法，请检查输入');
      } else if (this.matchedCount === 0) {
        this.showToast('本轮无规则触发');
      } else {
        this.showToast('命中 ' + this.matchedCount.toString() + ' 条规则，' +
          this.changeCount.toString() + ' 台设备变化，' +
          this.conflictCount.toString() + ' 处冲突');
      }
    } finally {
      this.evaluating = false;
    }
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 10 }) {
          // ---------- 顶部：2×2 设备状态卡 ----------
          Grid() {
            ForEach(this.deviceIds, (deviceId: string) => {
              GridItem() {
                DeviceCard({
                  deviceId: deviceId,
                  label: this.deviceLabelOf(deviceId),
                  state: this.deviceStateOf(deviceId),
                  conflict: this.isConflictDevice(deviceId),
                  onManual: (id: string, target: string): void => {
                    this.handleManualDevice(id, target);
                  }
                })
              }
            }, (deviceId: string) => deviceId)
          }
          .columnsTemplate('1fr 1fr')
          .columnsGap(10)
          .rowsGap(10)
          .rowsTemplate('1fr 1fr')
          .height(190)
          .width('100%')

          // ---------- 中部：3 条环境滑杆 ----------
          Column({ space: 4 }) {
            EnvSlider({
              label: this.envSpec('temperature').label,
              unit: this.envSpec('temperature').unit,
              min: this.envSpec('temperature').min,
              max: this.envSpec('temperature').max,
              step: this.envSpec('temperature').step,
              value: this.temperature,
              onCommit: (value: number): void => {
                this.commitEnv('temperature', value);
              }
            })
            EnvSlider({
              label: this.envSpec('humidity').label,
              unit: this.envSpec('humidity').unit,
              min: this.envSpec('humidity').min,
              max: this.envSpec('humidity').max,
              step: this.envSpec('humidity').step,
              value: this.humidity,
              onCommit: (value: number): void => {
                this.commitEnv('humidity', value);
              }
            })
            EnvSlider({
              label: this.envSpec('illuminance').label,
              unit: this.envSpec('illuminance').unit,
              min: this.envSpec('illuminance').min,
              max: this.envSpec('illuminance').max,
              step: this.envSpec('illuminance').step,
              value: this.illuminance,
              onCommit: (value: number): void => {
                this.commitEnv('illuminance', value);
              }
            })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor('#FFFFFF')
          .borderRadius(12)

          // ---------- 底部：评估按钮 + 结果摘要 ----------
          Button(this.evaluating ? '评估中…' : '执行一次评估')
            .width('100%')
            .height(48)
            .fontSize(17)
            .backgroundColor('#007AFF')
            .enabled(!this.evaluating)
            .onClick(() => {
              this.handleEvaluate();
            })

          ResultSummary({
            hasResult: this.hasResult,
            matchedCount: this.matchedCount,
            changeCount: this.changeCount,
            conflictCount: this.conflictCount,
            recordCount: this.historyCount
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 8 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      Feedback({ loading: this.evaluating, message: this.toastMessage })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
    // 页签切回看板时重新拉取权威状态：场景页/规则页的改动据此同步到设备卡与环境滑杆
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, ratio: number) => {
      if (isVisible) {
        this.syncFromModel();
      }
    })
  }
}
