/**
 * RulesPage.ets —— ② 规则编排页签
 * 规则列表（RuleRow）+ 底部「新增规则」→ 路由到 RuleEditPage。
 * 启停 Switch 即时写 ViewModel；与其它启用规则竞争同一设备的条目下方标注橙色提示。
 */

import { router } from '@kit.ArkUI';
import {
  AppState,
  COMPARE_OP_SYMBOL,
  DEVICE_CATALOG,
  ENV_CATALOG,
  Condition,
  Rule,
  RuleAction
} from '../model/Models';
import { RuleRow } from '../components/RuleRow';
import { getViewModel, hasViewModel } from '../viewmodel/AppContext';

@Component
export struct RulesPage {
  @State rules: Rule[] = [];

  aboutToAppear(): void {
    this.syncFromModel();
  }

  private syncFromModel(): void {
    if (!hasViewModel()) {
      return;
    }
    const state: AppState = getViewModel().getState();
    this.rules = state.rules;
  }

  /** 条件表达式：如「照度 < 200 lx 且 温度 >= 28 ℃」 */
  private conditionText(rule: Rule): string {
    const parts: string[] = [];
    for (let i = 0; i < rule.conditions.length; i++) {
      const c: Condition = rule.conditions[i];
      const label: string = ENV_CATALOG[c.field].label;
      const unit: string = ENV_CATALOG[c.field].unit;
      const symbol: string = COMPARE_OP_SYMBOL[c.op];
      parts.push(label + ' ' + symbol + ' ' + c.threshold.toString() + ' ' + unit);
    }
    return parts.length === 0 ? '（无条件）' : parts.join(' 且 ');
  }

  /** 动作摘要：如「灯光=DIM」 */
  private actionText(rule: Rule): string {
    const parts: string[] = [];
    for (let i = 0; i < rule.actions.length; i++) {
      const a: RuleAction = rule.actions[i];
      const label: string = DEVICE_CATALOG[a.deviceId] === undefined ? a.deviceId : DEVICE_CATALOG[a.deviceId].label;
      parts.push(label + '=' + a.targetState);
    }
    return parts.length === 0 ? '（无动作）' : parts.join('、');
  }

  /** 与其它「启用」规则竞争同一设备时的提示文案；无竞争返回空串。 */
  private competeText(rule: Rule): string {
    if (!rule.enabled) {
      return '';
    }
    const rivals: string[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      const other: Rule = this.rules[i];
      if (other.id === rule.id || !other.enabled) {
        continue;
      }
      let conflicted: boolean = false;
      for (let a = 0; a < rule.actions.length; a++) {
        for (let b = 0; b < other.actions.length; b++) {
          if (rule.actions[a].deviceId === other.actions[b].deviceId) {
            conflicted = true;
          }
        }
      }
      if (conflicted && rivals.indexOf(other.id) < 0) {
        rivals.push(other.id);
      }
    }
    return rivals.length === 0 ? '' : '与 ' + rivals.join('、') + ' 竞争同一设备';
  }

  private handleToggle(ruleId: string, enabled: boolean): void {
    if (!hasViewModel()) {
      return;
    }
    getViewModel().toggleRule(ruleId, enabled);
    this.syncFromModel();
  }

  private gotoCreate(): void {
    router.pushUrl({ url: 'pages/RuleEditPage' });
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text('规则编排')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
        Blank()
        Text('共 ' + this.rules.length.toString() + ' 条')
          .fontSize(13)
          .fontColor('#888888')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (this.rules.length === 0) {
        Column() {
          Text('暂无规则，点击下方「新增规则」创建')
            .fontSize(14)
            .fontColor('#999999')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.rules, (rule: Rule) => {
            ListItem() {
              Column({ space: 4 }) {
                RuleRow({
                  ruleId: rule.id,
                  ruleName: rule.name,
                  conditionText: this.conditionText(rule),
                  actionText: this.actionText(rule),
                  priority: rule.priority,
                  ruleEnabled: rule.enabled,
                  onToggle: (ruleId: string, enabled: boolean): void => {
                    this.handleToggle(ruleId, enabled);
                  }
                })
                if (this.competeText(rule).length > 0) {
                  Text(this.competeText(rule))
                    .fontSize(11)
                    .fontColor('#FF9500')
                    .width('100%')
                    .padding({ left: 12, right: 12, bottom: 4 })
                }
              }
            }
          }, (rule: Rule) => rule.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 8 })
        .scrollBar(BarState.Off)
      }

      // 底部：新增规则
      Button('新增规则')
        .width('100%')
        .height(46)
        .fontSize(16)
        .backgroundColor('#007AFF')
        .margin({ left: 16, right: 16, top: 8, bottom: 12 })
        .onClick(() => {
          this.gotoCreate();
        })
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
