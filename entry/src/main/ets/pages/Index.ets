/**
 * Index.ets
 * 应用唯一主入口：底部 4 页签 + 加载态门禁 + 一次性 hydrate。
 *
 * 保留 T04/T05a 的门禁与 hydrate 语义：
 *   - @StorageLink('isReady')：false 只渲染「正在恢复数据…」，杜绝默认态闪现与被回写；
 *   - isReady 首次变 true 时执行一次 syncFromModel()（hydrated 标记位保证只跑一次），
 *     把权威状态里的规则/日志条数同步到页签角标。
 * ①看板 DashboardPage / ②规则 RulesPage / ③场景 ScenesPage / ④日志 LogsPage 均为真实组件。
 */

import { AppState } from '../model/Models';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';
import { DashboardPage } from './DashboardPage';
import { RulesPage } from './RulesPage';
import { ScenesPage } from './ScenesPage';
import { LogsPage } from './LogsPage';

@Entry
@Component
struct Index {
  @StorageLink('isReady') @Watch('onReadyChanged') isReady: boolean = false;

  @State currentTabIndex: number = 0;
  @State ruleCount: number = 0;
  @State recordCount: number = 0;

  /** 标记位：确保 hydrate 只执行一次 */
  private hydrated: boolean = false;

  aboutToAppear(): void {
    this.tryHydrate();
  }

  onReadyChanged(): void {
    this.tryHydrate();
  }

  private tryHydrate(): void {
    if (!this.isReady || this.hydrated) {
      return;
    }
    if (!hasViewModel()) {
      return;
    }
    this.hydrated = true;
    this.syncFromModel();
  }

  /** 从 ViewModel 单例同步权威状态（供页签角标使用，子页各自负责自身数据）。 */
  syncFromModel(): void {
    if (!hasViewModel()) {
      return;
    }
    const state: AppState = getViewModel().getState();
    this.ruleCount = state.rules.length;
    this.recordCount = state.records.length;
  }

  build() {
    Column() {
      if (!this.isReady) {
        Column() {
          Text('正在恢复数据…')
            .fontSize(18)
            .fontColor('#666666')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#F2F3F5')
      } else {
        Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex }) {
          TabContent() {
            DashboardPage()
          }
          .tabBar('看板')

          TabContent() {
            RulesPage()
          }
          .tabBar('规则 ' + this.ruleCount.toString())

          TabContent() {
            ScenesPage()
          }
          .tabBar('场景')

          TabContent() {
            LogsPage()
          }
          .tabBar('日志 ' + this.recordCount.toString())
        }
        .barMode(BarMode.Fixed)
        .barHeight(56)
        .backgroundColor('#F2F3F5')
        .width('100%')
        .height('100%')
        .onChange((index: number) => {
          this.currentTabIndex = index;
          // 切页签时刷新角标，保证与子页操作后的状态一致
          this.syncFromModel();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F3F5')
  }
}
