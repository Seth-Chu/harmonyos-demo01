/**
 * RuleEditPage.ets —— 规则新增/编辑路由页（@Entry）
 * 名称 / 条件行（字段·运算符·阈值，可增删）/ 动作行（设备·目标状态，可增删）/ 优先级(1-100) / 启停。
 * 保存前做字段级校验，错误在**对应字段旁红字**提示；校验通过才写 ViewModel 并 router.back()。
 * 从 router.getParams() 取到 ruleId 走编辑，否则新建。
 */

import { router } from '@kit.ArkUI';
import {
  AppState,
  COMPARE_OP_LIST,
  COMPARE_OP_SYMBOL,
  CompareOp,
  Condition,
  DEVICE_CATALOG,
  DEVICE_IDS,
  ENV_CATALOG,
  ENV_FIELDS,
  EnvField,
  EnvSpec,
  Rule,
  RuleAction,
  isFiniteNumber
} from '../model/Models';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';

@Entry
@Component
struct RuleEditPage {
  @State editingId: string = '';
  @State ruleName: string = '';
  @State priorityText: string = '50';
  @State ruleEnabled: boolean = true;

  // 条件行（三个平行数组，索引对齐）
  @State condFields: string[] = [];
  @State condOps: string[] = [];
  @State condTexts: string[] = [];

  // 动作行
  @State actDevices: string[] = [];
  @State actStates: string[] = [];

  // 字段级错误（红字）
  @State nameError: string = '';
  @State priorityError: string = '';
  @State conditionError: string = '';
  @State actionError: string = '';

  aboutToAppear(): void {
    this.loadFromParams();
  }

  /** 有 ruleId 走编辑，否则给一条空白新建模板。 */
  private loadFromParams(): void {
    let id: string = '';
    const raw: Object = router.getParams();
    if (raw !== undefined && raw !== null) {
      const rec: Record<string, Object> = raw as Record<string, Object>;
      const idVal: Object | undefined = rec['ruleId'];
      if (typeof idVal === 'string') {
        id = idVal;
      }
    }

    if (id.length > 0 && hasViewModel()) {
      const state: AppState = getViewModel().getState();
      let found: Rule | undefined = undefined;
      for (let i = 0; i < state.rules.length; i++) {
        if (state.rules[i].id === id) {
          found = state.rules[i];
        }
      }
      if (found !== undefined) {
        this.editingId = found.id;
        this.ruleName = found.name;
        this.priorityText = found.priority.toString();
        this.ruleEnabled = found.enabled;
        const fs: string[] = [];
        const os: string[] = [];
        const ts: string[] = [];
        for (let i = 0; i < found.conditions.length; i++) {
          fs.push(found.conditions[i].field);
          os.push(found.conditions[i].op);
          ts.push(found.conditions[i].threshold.toString());
        }
        this.condFields = fs;
        this.condOps = os;
        this.condTexts = ts;
        const ds: string[] = [];
        const ss: string[] = [];
        for (let i = 0; i < found.actions.length; i++) {
          ds.push(found.actions[i].deviceId);
          ss.push(found.actions[i].targetState);
        }
        this.actDevices = ds;
        this.actStates = ss;
        return;
      }
    }

    // 新建默认：1 个条件 + 1 个动作
    this.editingId = '';
    this.ruleName = '';
    this.priorityText = '50';
    this.ruleEnabled = true;
    this.condFields = ['temperature'];
    this.condOps = ['GTE'];
    this.condTexts = ['30'];
    this.actDevices = ['ac'];
    this.actStates = ['COOL'];
  }

  private cycle(list: string[], current: string): string {
    const idx: number = list.indexOf(current);
    return list[(idx + 1) % list.length];
  }

  private cycleConditionField(index: number): void {
    const copy: string[] = this.condFields.slice();
    copy[index] = this.cycle(ENV_FIELDS, copy[index]);
    this.condFields = copy;
  }

  private cycleConditionOp(index: number): void {
    const copy: string[] = this.condOps.slice();
    copy[index] = this.cycle(COMPARE_OP_LIST, copy[index]);
    this.condOps = copy;
  }

  private setThresholdText(index: number, text: string): void {
    const copy: string[] = this.condTexts.slice();
    copy[index] = text;
    this.condTexts = copy;
  }

  private cycleActionDevice(index: number): void {
    const devices: string[] = this.actDevices.slice();
    const states: string[] = this.actStates.slice();
    const nextDevice: string = this.cycle(DEVICE_IDS, devices[index]);
    devices[index] = nextDevice;
    // 设备变了，目标状态重置为该设备默认态，避免出现非法组合
    states[index] = DEVICE_CATALOG[nextDevice].defaultState;
    this.actDevices = devices;
    this.actStates = states;
  }

  private cycleActionState(index: number): void {
    const states: string[] = this.actStates.slice();
    const device: string = this.actDevices[index];
    states[index] = this.cycle(DEVICE_CATALOG[device].states, states[index]);
    this.actStates = states;
  }

  private addCondition(): void {
    const fs: string[] = this.condFields.slice();
    const os: string[] = this.condOps.slice();
    const ts: string[] = this.condTexts.slice();
    fs.push('temperature');
    os.push('GTE');
    ts.push('26');
    this.condFields = fs;
    this.condOps = os;
    this.condTexts = ts;
  }

  private removeCondition(index: number): void {
    const fs: string[] = this.condFields.slice();
    const os: string[] = this.condOps.slice();
    const ts: string[] = this.condTexts.slice();
    fs.splice(index, 1);
    os.splice(index, 1);
    ts.splice(index, 1);
    this.condFields = fs;
    this.condOps = os;
    this.condTexts = ts;
  }

  private addAction(): void {
    const ds: string[] = this.actDevices.slice();
    const ss: string[] = this.actStates.slice();
    ds.push('light');
    ss.push(DEVICE_CATALOG['light'].defaultState);
    this.actDevices = ds;
    this.actStates = ss;
  }

  private removeAction(index: number): void {
    const ds: string[] = this.actDevices.slice();
    const ss: string[] = this.actStates.slice();
    ds.splice(index, 1);
    ss.splice(index, 1);
    this.actDevices = ds;
    this.actStates = ss;
  }

  /** 字段级校验：全部错误落到对应字段旁的红字。 */
  private validate(): boolean {
    this.nameError = this.ruleName.length === 0 ? '规则名称不能为空' : '';

    const p: number = parseFloat(this.priorityText);
    if (!isFiniteNumber(p) || p < 1 || p > 100 || Math.floor(p) !== p) {
      this.priorityError = '优先级必须为 1-100 的整数';
    } else {
      this.priorityError = '';
    }

    let condErr: string = '';
    if (this.condFields.length === 0) {
      condErr = '至少需要一个条件';
    } else {
      for (let i = 0; i < this.condFields.length; i++) {
        if (ENV_FIELDS.indexOf(this.condFields[i]) < 0) {
          condErr = '第 ' + (i + 1).toString() + ' 行条件字段非法';
          break;
        }
        if (COMPARE_OP_LIST.indexOf(this.condOps[i]) < 0) {
          condErr = '第 ' + (i + 1).toString() + ' 行运算符非法';
          break;
        }
        const t: number = parseFloat(this.condTexts[i]);
        if (!isFiniteNumber(t)) {
          condErr = '第 ' + (i + 1).toString() + ' 行阈值必须为数字';
          break;
        }
        const spec: EnvSpec = ENV_CATALOG[this.condFields[i]];
        if (t < spec.min || t > spec.max) {
          condErr = '第 ' + (i + 1).toString() + ' 行阈值需在 ' +
            spec.min.toString() + '~' + spec.max.toString() + ' ' + spec.unit + ' 之间';
          break;
        }
      }
    }
    this.conditionError = condErr;

    let actErr: string = '';
    if (this.actDevices.length === 0) {
      actErr = '至少需要一个动作';
    } else {
      const seen: Record<string, boolean> = {};
      for (let i = 0; i < this.actDevices.length; i++) {
        const device: string = this.actDevices[i];
        if (DEVICE_IDS.indexOf(device) < 0) {
          actErr = '第 ' + (i + 1).toString() + ' 行动作设备非法';
          break;
        }
        if (DEVICE_CATALOG[device].states.indexOf(this.actStates[i]) < 0) {
          actErr = '第 ' + (i + 1).toString() + ' 行目标状态不属于该设备';
          break;
        }
        if (seen[device] === true) {
          actErr = '同一规则内设备 ' + DEVICE_CATALOG[device].label + ' 重复，请删除多余动作';
          break;
        }
        seen[device] = true;
      }
    }
    this.actionError = actErr;

    return this.nameError.length === 0 && this.priorityError.length === 0 &&
      this.conditionError.length === 0 && this.actionError.length === 0;
  }

  private handleSave(): void {
    if (!this.validate() || !hasViewModel()) {
      return;
    }
    const conditions: Condition[] = [];
    for (let i = 0; i < this.condFields.length; i++) {
      const condition: Condition = {
        field: this.condFields[i] as EnvField,
        op: this.condOps[i] as CompareOp,
        threshold: parseFloat(this.condTexts[i])
      };
      conditions.push(condition);
    }
    const actions: RuleAction[] = [];
    for (let i = 0; i < this.actDevices.length; i++) {
      const action: RuleAction = { deviceId: this.actDevices[i], targetState: this.actStates[i] };
      actions.push(action);
    }
    const rule: Rule = {
      id: this.editingId.length > 0 ? this.editingId : 'R' + Date.now().toString(),
      name: this.ruleName,
      enabled: this.ruleEnabled,
      priority: parseFloat(this.priorityText),
      logic: 'AND',
      conditions: conditions,
      actions: actions,
      createdAt: 0,
      updatedAt: 0
    };
    getViewModel().saveRule(rule);
    router.back();
  }

  @Builder
  fieldError(text: string) {
    if (text.length > 0) {
      Text(text)
        .fontSize(12)
        .fontColor('#FF3B30')
        .width('100%')
    }
  }

  build() {
    Column() {
      Row() {
        Text('‹ 返回')
          .fontSize(16)
          .fontColor('#007AFF')
          .onClick(() => {
            router.back();
          })
        Blank()
        Text(this.editingId.length > 0 ? '编辑规则' : '新增规则')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
        Blank()
        Text('　')
          .fontSize(16)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Scroll() {
        Column({ space: 12 }) {
          // ---------- 名称 ----------
          Column({ space: 4 }) {
            Text('规则名称').fontSize(13).fontColor('#666666').width('100%')
            TextInput({ text: this.ruleName, placeholder: '例如：夜间补光' })
              .onChange((value: string) => {
                this.ruleName = value;
              })
            this.fieldError(this.nameError)
          }
          .width('100%')

          // ---------- 优先级 ----------
          Column({ space: 4 }) {
            Text('优先级（1-100，数值越大越优先）').fontSize(13).fontColor('#666666').width('100%')
            TextInput({ text: this.priorityText, placeholder: '1-100' })
              .type(InputType.Number)
              .onChange((value: string) => {
                this.priorityText = value;
              })
            this.fieldError(this.priorityError)
          }
          .width('100%')

          // ---------- 条件 ----------
          Column({ space: 6 }) {
            Row() {
              Text('条件（AND 组合）').fontSize(13).fontColor('#666666')
              Blank()
              Text('+ 添加条件')
                .fontSize(13)
                .fontColor('#007AFF')
                .onClick(() => {
                  this.addCondition();
                })
            }
            .width('100%')

            ForEach(this.condFields, (field: string, index: number) => {
              Row({ space: 6 }) {
                Text(ENV_CATALOG[field].label)
                  .fontSize(13)
                  .fontColor('#007AFF')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .backgroundColor('#EAF4FF')
                  .borderRadius(8)
                  .onClick(() => {
                    this.cycleConditionField(index);
                  })

                Text(COMPARE_OP_SYMBOL[this.condOps[index]])
                  .fontSize(13)
                  .fontColor('#007AFF')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .backgroundColor('#EAF4FF')
                  .borderRadius(8)
                  .onClick(() => {
                    this.cycleConditionOp(index);
                  })

                TextInput({ text: this.condTexts[index], placeholder: '阈值' })
                  .type(InputType.Number)
                  .layoutWeight(1)
                  .onChange((value: string) => {
                    this.setThresholdText(index, value);
                  })

                Text('删除')
                  .fontSize(12)
                  .fontColor('#FF3B30')
                  .onClick(() => {
                    this.removeCondition(index);
                  })
              }
              .width('100%')
            }, (field: string, index: number) => 'c' + index.toString())

            this.fieldError(this.conditionError)
          }
          .width('100%')

          // ---------- 动作 ----------
          Column({ space: 6 }) {
            Row() {
              Text('动作').fontSize(13).fontColor('#666666')
              Blank()
              Text('+ 添加动作')
                .fontSize(13)
                .fontColor('#007AFF')
                .onClick(() => {
                  this.addAction();
                })
            }
            .width('100%')

            ForEach(this.actDevices, (device: string, index: number) => {
              Row({ space: 6 }) {
                Text(DEVICE_CATALOG[device].label)
                  .fontSize(13)
                  .fontColor('#007AFF')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .backgroundColor('#EAF4FF')
                  .borderRadius(8)
                  .onClick(() => {
                    this.cycleActionDevice(index);
                  })

                Text('→')
                  .fontSize(13)
                  .fontColor('#999999')

                Text(this.actStates[index])
                  .fontSize(13)
                  .fontColor('#34C759')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .backgroundColor('#EAFBEF')
                  .borderRadius(8)
                  .onClick(() => {
                    this.cycleActionState(index);
                  })

                Blank()

                Text('删除')
                  .fontSize(12)
                  .fontColor('#FF3B30')
                  .onClick(() => {
                    this.removeAction(index);
                  })
              }
              .width('100%')
            }, (device: string, index: number) => 'a' + index.toString())

            this.fieldError(this.actionError)
          }
          .width('100%')

          // ---------- 启停 ----------
          Row() {
            Text('启用该规则').fontSize(15).fontColor('#333333')
            Blank()
            Toggle({ type: ToggleType.Switch, isOn: this.ruleEnabled })
              .onChange((isOn: boolean) => {
                this.ruleEnabled = isOn;
              })
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 16 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      Button('保存规则')
        .width('100%')
        .height(48)
        .fontSize(17)
        .backgroundColor('#007AFF')
        .margin({ left: 16, right: 16, top: 8, bottom: 16 })
        .onClick(() => {
          this.handleSave();
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
  }
}
