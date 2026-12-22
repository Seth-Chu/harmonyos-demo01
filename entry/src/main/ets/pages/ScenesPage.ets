/**
 * ScenesPage.ets —— ③ 场景演练页签
 * 3 张预设场景卡（名称 / 输入数据 / 预期命中与终态）+「加载并演练」+「重置」+「连续演练」开关(P1)。
 *
 * 连续演练默认关闭：关闭时 selectScene(id, resetDevices=true) → 每次从默认设备态开始；
 * 开启时 resetDevices=false → 在上一次结果基础上叠加，UI 上明示该差异。
 * 场景数据与预期终态取自 Models 的 PRESET_SCENES 与 PRD §9.1 的契约值；实际结果一律取 ViewModel。
 */

import {
  AppState,
  ExecutionRecord,
  EvaluationResult,
  PresetScene,
  PRESET_SCENES
} from '../model/Models';
import { Feedback } from '../components/Feedback';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';

@Component
export struct ScenesPage {
  @State activeSceneId: string = 'A';
  /** 连续演练（P1）：开启时不重置默认设备态 */
  @State continuous: boolean = false;
  @State toastMessage: string = '';
  @State running: boolean = false;

  aboutToAppear(): void {
    this.syncFromModel();
  }

  private syncFromModel(): void {
    if (!hasViewModel()) {
      return;
    }
    const state: AppState = getViewModel().getState();
    this.activeSceneId = state.activeSceneId;
  }

  /** 输入数据文案：来自 PRESET_SCENES 的 snapshot。 */
  private inputText(scene: PresetScene): string {
    return scene.snapshot.temperature.toString() + '℃ / ' +
      scene.snapshot.humidity.toString() + '%RH / ' +
      scene.snapshot.illuminance.toString() + 'lx';
  }

  /** 预期命中与终态摘要（PRD §9.1 T01/T02/T03 冻结契约值，仅作对照参考）。 */
  private expectedText(sceneId: string): string {
    if (sceneId === 'A') {
      return '预期命中 R3、R2、R1；终态 灯光DIM / 风扇HIGH / 空调COOL / 窗帘HALF（2 处冲突）';
    }
    if (sceneId === 'B') {
      return '预期命中 R4、R1；终态 灯光ON / 风扇OFF / 空调HEAT / 窗帘CLOSED（1 处冲突）';
    }
    if (sceneId === 'C') {
      return '预期命中 R5；终态 灯光OFF / 风扇OFF / 空调OFF / 窗帘OPEN（无冲突）';
    }
    return '自定义环境';
  }

  private showToast(message: string): void {
    this.toastMessage = message;
    setTimeout((): void => {
      this.toastMessage = '';
    }, 2600);
  }

  /** 加载场景并自动演练一次。 */
  private async loadAndRun(sceneId: string): Promise<void> {
    if (!hasViewModel() || this.running) {
      return;
    }
    this.running = true;
    try {
      const resetDevices: boolean = !this.continuous;
      getViewModel().selectScene(sceneId, resetDevices);
      await getViewModel().runEvaluation();
      this.syncFromModel();

      const last: EvaluationResult = getViewModel().getLastResult();
      const record: ExecutionRecord = last.record;
      if (last.rejected) {
        this.showToast('环境数据非法');
      } else if (last.matchedRuleIds.length === 0) {
        this.showToast('场景 ' + sceneId + '：本轮无规则触发');
      } else {
        this.showToast('场景 ' + sceneId + '：命中 ' + last.matchedRuleIds.length.toString() +
          ' 条规则，' + record.deviceChanges.length.toString() + ' 台设备变化，' +
          record.conflictCount.toString() + ' 处冲突');
      }
    } finally {
      this.running = false;
    }
  }

  /** 重置：把当前场景重新加载到默认设备态。 */
  private async handleReset(): Promise<void> {
    if (!hasViewModel() || this.running) {
      return;
    }
    this.running = true;
    try {
      getViewModel().selectScene(this.activeSceneId, true);
      this.syncFromModel();
      this.showToast('已重置场景 ' + this.activeSceneId + ' 到默认设备态');
    } finally {
      this.running = false;
    }
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 12 }) {
          // 连续演练开关
          Row() {
            Column({ space: 2 }) {
              Text('连续演练')
                .fontSize(15)
                .fontColor('#333333')
              Text(this.continuous ? '开启：不重置设备态，在上次结果上叠加' : '关闭：每次从默认设备态开始')
                .fontSize(11)
                .fontColor('#999999')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.continuous })
              .onChange((isOn: boolean) => {
                this.continuous = isOn;
              })
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)

          // 3 张场景卡
          ForEach(PRESET_SCENES, (scene: PresetScene) => {
            Column({ space: 8 }) {
              Row() {
                Text(scene.name)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#333333')
                Blank()
                if (this.activeSceneId === scene.id) {
                  Text('当前')
                    .fontSize(11)
                    .fontColor(Color.White)
                    .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                    .backgroundColor('#007AFF')
                    .borderRadius(8)
                }
              }
              .width('100%')

              Text('输入：' + this.inputText(scene))
                .fontSize(13)
                .fontColor('#666666')
                .width('100%')

              Text(this.expectedText(scene.id))
                .fontSize(12)
                .fontColor('#888888')
                .width('100%')

              Button(this.running ? '演练中…' : '加载并演练')
                .width('100%')
                .height(38)
                .fontSize(14)
                .backgroundColor('#007AFF')
                .enabled(!this.running)
                .onClick(() => {
                  this.loadAndRun(scene.id);
                })
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)
          }, (scene: PresetScene) => scene.id)

          Button('重置当前场景设备态')
            .width('100%')
            .height(40)
            .fontSize(14)
            .backgroundColor('#F0F0F0')
            .fontColor('#333333')
            .enabled(!this.running)
            .onClick(() => {
              this.handleReset();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 16 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      Feedback({ loading: this.running, message: this.toastMessage })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, ratio: number) => {
      if (isVisible) {
        this.syncFromModel();
      }
    })
  }
}
