/**
 * LogsPage.ets —— ④ 执行日志页签
 * 记录列表（LogRow，最新在前）+ 点击进入 LogDetailPage 查看四分区详情。
 * 冲突条目由 LogRow 内置高亮（橙色底 + 橙色「冲突 N」徽标）。
 */

import { router } from '@kit.ArkUI';
import { AppState, ExecutionRecord } from '../model/Models';
import { LogRow } from '../components/LogRow';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';

@Component
export struct LogsPage {
  @State records: ExecutionRecord[] = [];

  aboutToAppear(): void {
    this.syncFromModel();
  }

  private syncFromModel(): void {
    if (!hasViewModel()) {
      return;
    }
    const state: AppState = getViewModel().getState();
    // 最新的排在前面
    const reversed: ExecutionRecord[] = [];
    for (let i = state.records.length - 1; i >= 0; i--) {
      reversed.push(state.records[i]);
    }
    this.records = reversed;
  }

  private pad2(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  private formatTime(timestamp: number): string {
    const d: Date = new Date(timestamp);
    return this.pad2(d.getHours()) + ':' + this.pad2(d.getMinutes()) + ':' + this.pad2(d.getSeconds());
  }

  private openDetail(recordId: string): void {
    router.pushUrl({
      url: 'pages/LogDetailPage',
      params: { recordId: recordId }
    });
  }

  build() {
    Column() {
      Row() {
        Text('执行日志')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
        Blank()
        Text('共 ' + this.records.length.toString() + ' 条（上限 200）')
          .fontSize(12)
          .fontColor('#888888')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (this.records.length === 0) {
        Column() {
          Text('暂无执行记录\n到「看板」页点击「执行一次评估」后生成')
            .fontSize(14)
            .fontColor('#999999')
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.records, (record: ExecutionRecord) => {
            ListItem() {
              Column() {
                LogRow({
                  timeText: this.formatTime(record.timestamp),
                  sceneText: record.sceneId,
                  matchedCount: record.matchedRuleIds.length,
                  changeCount: record.deviceChanges.length,
                  conflictCount: record.conflictCount
                })
              }
              .width('100%')
              .onClick(() => {
                this.openDetail(record.id);
              })
            }
          }, (record: ExecutionRecord) => record.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 12 })
        .scrollBar(BarState.Off)
      }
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
