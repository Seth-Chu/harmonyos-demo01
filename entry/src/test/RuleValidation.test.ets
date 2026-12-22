/**
 * RuleValidation.test.ets —— T03 套件：T07 非法规则被拒绝（异常，1 条）
 * 覆盖 6 类非法：conditions 空 / actions 空 / deviceId 非白名单 /
 * targetState 不属于该设备枚举 / priority 越界(0) / 同规则内同 deviceId 重复动作；
 * 断言 validateRule() 均 valid=false 且 errors 含对应字段的关键词；
 * 规则集不被修改；DEFAULT_RULES 整体校验 valid=true。
 */

import { describe, it, expect } from '@ohos/hypium';
import {
  DEFAULT_RULES,
  Rule,
  RuleAction,
  ValidationResult,
  cloneRule,
  cloneRules
} from '../main/ets/model/Models';
import { RuleEngine } from '../main/ets/engine/RuleEngine';

export default function ruleValidationTest() {
  describe('ruleValidation', () => {
    it('T07_invalidRulesRejected', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const rulesBefore: string = JSON.stringify(cloneRules(DEFAULT_RULES));

      // 基准：R1 为合法规则，逐例克隆后只破坏一个字段。
      const base: Rule = cloneRule(DEFAULT_RULES[0]);

      // 1) conditions 为空
      const emptyConditions: Rule = cloneRule(base);
      emptyConditions.conditions = [];
      const r1: ValidationResult = engine.validateRule(emptyConditions);
      expect(r1.valid).assertEqual(false);
      expect(r1.errors.length > 0).assertEqual(true);
      expect(r1.errors.join('|')).assertContain('条件');

      // 2) actions 为空
      const emptyActions: Rule = cloneRule(base);
      emptyActions.actions = [];
      const r2: ValidationResult = engine.validateRule(emptyActions);
      expect(r2.valid).assertEqual(false);
      expect(r2.errors.join('|')).assertContain('动作');

      // 3) deviceId 不在 4 类白名单
      const badDevice: RuleAction[] = [{ deviceId: 'heater', targetState: 'ON' }];
      const badDeviceRule: Rule = cloneRule(base);
      badDeviceRule.actions = badDevice;
      const r3: ValidationResult = engine.validateRule(badDeviceRule);
      expect(r3.valid).assertEqual(false);
      expect(r3.errors.join('|')).assertContain('设备');

      // 4) targetState 不属于该设备枚举（fan 无 COOL）
      const badState: RuleAction[] = [{ deviceId: 'fan', targetState: 'COOL' }];
      const badStateRule: Rule = cloneRule(base);
      badStateRule.actions = badState;
      const r4: ValidationResult = engine.validateRule(badStateRule);
      expect(r4.valid).assertEqual(false);
      expect(r4.errors.join('|')).assertContain('状态');

      // 5) priority 越界（0 不在 1–100）
      const badPriorityRule: Rule = cloneRule(base);
      badPriorityRule.priority = 0;
      const r5: ValidationResult = engine.validateRule(badPriorityRule);
      expect(r5.valid).assertEqual(false);
      expect(r5.errors.join('|')).assertContain('priority');

      // 6) 同规则内同 deviceId 重复动作
      const dupActions: RuleAction[] = [
        { deviceId: 'light', targetState: 'ON' },
        { deviceId: 'light', targetState: 'DIM' }
      ];
      const dupRule: Rule = cloneRule(base);
      dupRule.actions = dupActions;
      const r6: ValidationResult = engine.validateRule(dupRule);
      expect(r6.valid).assertEqual(false);
      expect(r6.errors.join('|')).assertContain('重复');

      // 规则集不被修改（校验为纯函数，不产生副作用）
      const rulesAfter: string = JSON.stringify(DEFAULT_RULES);
      expect(rulesAfter).assertEqual(rulesBefore);

      // DEFAULT_RULES 整体校验全部合法
      let allValid: boolean = true;
      for (let i = 0; i < DEFAULT_RULES.length; i++) {
        const check: ValidationResult = engine.validateRule(DEFAULT_RULES[i]);
        if (!check.valid) {
          allValid = false;
        }
      }
      expect(allValid).assertEqual(true);
      expect(DEFAULT_RULES.length).assertEqual(5);
    });
  });
}
