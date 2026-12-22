/**
 * LogDetailPage.ets —— 执行日志详情路由页（@Entry）
 * 四个分区：触发条件（实测值/阈值/是否通过）、设备变化（from→to）、
 *          执行顺序（seq 序列）、冲突裁决（被抑制动作 + suppressedByRuleId + reason）。
 * 底部「前往调整该规则」：跳到 RuleEditPage 编辑与之冲突的规则（优先取首个被抑制条目所属规则）。
 */

import { router } from '@kit.ArkUI';
import {
  AppState,
  COMPARE_OP_SYMBOL,
  DeviceChange,
  ENV_CATALOG,
  ExecutionRecord,
  LogEntry,
  ConditionTrace,
  DEVICE_CATALOG
} from '../model/Models';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';

@Entry
@Component
struct LogDetailPage {
  @State recordId: string = '';
  @State found: boolean = false;
  @State sceneId: string = '';
  @State timeText: string = '';
  @State matchedCount: number = 0;
  @State conflictCount: number = 0;
  @State traces: ConditionTrace[] = [];
  @State changes: DeviceChange[] = [];
  @State orderText: string = '';
  @State suppressed: LogEntry[] = [];
  @State targetRuleId: string = '';

  aboutToAppear(): void {
    this.loadFromParams();
  }

  private pad2(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  private formatTime(timestamp: number): string {
    const d: Date = new Date(timestamp);
    return this.pad2(d.getHours()) + ':' + this.pad2(d.getMinutes()) + ':' + this.pad2(d.getSeconds());
  }

  private loadFromParams(): void {
    let id: string = '';
    const raw: Object = router.getParams();
    if (raw !== undefined && raw !== null) {
      const rec: Record<string, Object> = raw as Record<string, Object>;
      const v: Object | undefined = rec['recordId'];
      if (typeof v === 'string') {
        id = v;
      }
    }
    this.recordId = id;
    if (!hasViewModel() || id.length === 0) {
      return;
    }
    const state: AppState = getViewModel().getState();
    let record: ExecutionRecord | undefined = undefined;
    for (let i = 0; i < state.records.length; i++) {
      if (state.records[i].id === id) {
        record = state.records[i];
      }
    }
    if (record === undefined) {
      return;
    }

    this.found = true;
    this.sceneId = record.sceneId;
    this.timeText = this.formatTime(record.timestamp);
    this.matchedCount = record.matchedRuleIds.length;
    this.conflictCount = record.conflictCount;
    this.traces = record.conditionTraces;
    this.changes = record.deviceChanges;

    const seqs: string[] = [];
    for (let i = 0; i < record.executionOrder.length; i++) {
      seqs.push('#' + record.executionOrder[i].toString());
    }
    this.orderText = seqs.length === 0 ? '（本轮无实际执行动作）' : seqs.join(' → ');

    const sup: LogEntry[] = [];
    let firstSuppressedRule: string = '';
    for (let i = 0; i < record.entries.length; i++) {
      if (record.entries[i].status === 'SUPPRESSED') {
        sup.push(record.entries[i]);
        if (firstSuppressedRule.length === 0) {
          firstSuppressedRule = record.entries[i].suppressedByRuleId;
        }
      }
    }
    this.suppressed = sup;
    this.targetRuleId = firstSuppressedRule.length > 0
      ? firstSuppressedRule
      : (record.matchedRuleIds.length > 0 ? record.matchedRuleIds[0] : '');
  }

  private deviceLabel(deviceId: string): string {
    return DEVICE_CATALOG[deviceId] === undefined ? deviceId : DEVICE_CATALOG[deviceId].label;
  }

  private traceTitle(trace: ConditionTrace): string {
    const label: string = ENV_CATALOG[trace.field] === undefined ? trace.field : ENV_CATALOG[trace.field].label;
    const unit: string = ENV_CATALOG[trace.field] === undefined ? '' : ENV_CATALOG[trace.field].unit;
    return trace.ruleId + ' · ' + label + ' ' + COMPARE_OP_SYMBOL[trace.op] + ' ' +
      trace.threshold.toString() + unit;
  }

  private gotoAdjustRule(): void {
    if (this.targetRuleId.length === 0) {
      return;
    }
    router.pushUrl({
      url: 'pages/RuleEditPage',
      params: { ruleId: this.targetRuleId }
    });
  }

  @Builder
  sectionTitle(title: string) {
    Text(title)
      .fontSize(15)
      .fontWeight(FontWeight.Bold)
      .fontColor('#333333')
      .width('100%')
      .padding({ top: 4, bottom: 4 })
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
        Text('日志详情')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
        Blank()
        Text('　')
          .fontSize(16)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (!this.found) {
        Column() {
          Text('未找到该条记录（可能已被 FIFO 裁剪）')
            .fontSize(14)
            .fontColor('#999999')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column({ space: 10 }) {
            // 概览
            Column({ space: 4 }) {
              Text(this.timeText + ' · 场景 ' + this.sceneId)
                .fontSize(14)
                .fontColor('#333333')
                .width('100%')
              Text('命中 ' + this.matchedCount.toString() + ' 条 · 设备变化 ' +
                this.changes.length.toString() + ' 台 · 冲突 ' + this.conflictCount.toString() + ' 处')
                .fontSize(13)
                .fontColor('#666666')
                .width('100%')
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)

            // ① 触发条件
            Column({ space: 2 }) {
              this.sectionTitle('① 触发条件（实测值 / 阈值 / 是否通过）')
              ForEach(this.traces, (trace: ConditionTrace) => {
                Row() {
                  Text(this.traceTitle(trace))
                    .fontSize(12)
                    .fontColor('#333333')
                    .layoutWeight(1)
                  Text(trace.actual.toString())
                    .fontSize(12)
                    .fontColor('#007AFF')
                  Text(trace.passed ? '  通过' : '  未通过')
                    .fontSize(12)
                    .fontColor(trace.passed ? '#34C759' : '#FF9500')
                }
                .width('100%')
                .padding({ top: 3, bottom: 3 })
              }, (trace: ConditionTrace, index: number) =>
                trace.ruleId + trace.field + index.toString())
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)

            // ② 设备变化
            Column({ space: 2 }) {
              this.sectionTitle('② 设备变化（from → to）')
              if (this.changes.length === 0) {
                Text('本轮无设备状态变化')
                  .fontSize(12)
                  .fontColor('#999999')
                  .width('100%')
              } else {
                ForEach(this.changes, (change: DeviceChange) => {
                  Row() {
                    Text(this.deviceLabel(change.deviceId))
                      .fontSize(12)
                      .fontColor('#333333')
                      .width(72)
                    Text(change.fromState + ' → ' + change.toState)
                      .fontSize(12)
                      .fontColor('#34C759')
                      .layoutWeight(1)
                    Text('#' + change.seq.toString() + ' ' + change.ruleId)
                      .fontSize(11)
                      .fontColor('#999999')
                  }
                  .width('100%')
                  .padding({ top: 3, bottom: 3 })
                }, (change: DeviceChange) => change.deviceId + change.seq.toString())
              }
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)

            // ③ 执行顺序
            Column({ space: 2 }) {
              this.sectionTitle('③ 执行顺序（seq 序列）')
              Text(this.orderText)
                .fontSize(13)
                .fontColor('#007AFF')
                .width('100%')
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)

            // ④ 冲突裁决
            Column({ space: 2 }) {
              this.sectionTitle('④ 冲突裁决（被抑制动作 / 裁决原因）')
              if (this.suppressed.length === 0) {
                Text('本轮无冲突，所有动作均按优先级执行')
                  .fontSize(12)
                  .fontColor('#999999')
                  .width('100%')
              } else {
                ForEach(this.suppressed, (entry: LogEntry) => {
                  Column({ space: 2 }) {
                    Row() {
                      Text('#' + entry.seq.toString() + ' ' + entry.ruleId + ' ' +
                        this.deviceLabel(entry.deviceId) + '→' + entry.targetState)
                        .fontSize(12)
                        .fontColor('#FF9500')
                        .layoutWeight(1)
                      Text('被 ' + entry.suppressedByRuleId + ' 抑制')
                        .fontSize(11)
                        .fontColor('#FF3B30')
                    }
                    .width('100%')
                    Text(entry.reason)
                      .fontSize(11)
                      .fontColor('#888888')
                      .width('100%')
                  }
                  .width('100%')
                  .padding({ top: 4, bottom: 4 })
                }, (entry: LogEntry) => 's' + entry.seq.toString())
              }
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#FFF6E9')
            .borderRadius(12)
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 16 })
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)

        Button(this.targetRuleId.length > 0 ? '前往调整规则 ' + this.targetRuleId : '无可调整规则')
          .width('100%')
          .height(46)
          .fontSize(15)
          .backgroundColor(this.targetRuleId.length > 0 ? '#007AFF' : '#C7C7CC')
          .enabled(this.targetRuleId.length > 0)
          .margin({ left: 16, right: 16, top: 8, bottom: 16 })
          .onClick(() => {
            this.gotoAdjustRule();
          })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
  }
}
