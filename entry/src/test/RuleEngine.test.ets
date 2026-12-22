/**
 * RuleEngine.test.ets —— T03 规则引擎纯逻辑套件（7 条）
 * T01 正常 / T02 正常 / T03 正常 / T04 边界 / T05 边界 / T09 正常 / T12 正常
 * 全部使用内存对象 Mock 输入，不依赖设备 / 模拟器；引擎纯函数，now / recordId 由调用方传入。
 */

import { describe, it, expect } from '@ohos/hypium';
import {
  DEFAULT_DEVICES,
  DEFAULT_RULES,
  DeviceStateMap,
  EnvironmentSnapshot,
  EvaluateInput,
  EvaluationResult,
  Rule,
  cloneDevices,
  cloneRules
} from '../main/ets/model/Models';
import { RuleEngine } from '../main/ets/engine/RuleEngine';

function makeInput(sceneId: string, temperature: number, humidity: number, illuminance: number,
                   rules: Rule[], devices: DeviceStateMap, now: number, recordId: string): EvaluateInput {
  const snapshot: EnvironmentSnapshot = {
    temperature: temperature,
    humidity: humidity,
    illuminance: illuminance,
    updatedAt: now
  };
  const input: EvaluateInput = {
    snapshot: snapshot,
    rules: rules,
    devices: devices,
    sceneId: sceneId,
    now: now,
    recordId: recordId
  };
  return input;
}

export default function ruleEngineTest() {
  describe('ruleEngine', () => {
    // T01 正常：高温高湿冲突裁决（场景 A 32/78/120）
    it('T01_highTempHumidityConflict', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const input: EvaluateInput = makeInput('A', 32, 78, 120,
        cloneRules(DEFAULT_RULES), cloneDevices(DEFAULT_DEVICES), 1000, 'rec-t01');
      const result: EvaluationResult = engine.evaluate(input);

      expect(result.rejected).assertEqual(false);
      expect(result.matchedRuleIds.length).assertEqual(3);
      expect(result.matchedRuleIds[0]).assertEqual('R3');
      expect(result.matchedRuleIds[1]).assertEqual('R2');
      expect(result.matchedRuleIds[2]).assertEqual('R1');
      expect(result.nextDevices['light']).assertEqual('DIM');
      expect(result.nextDevices['fan']).assertEqual('HIGH');
      expect(result.nextDevices['ac']).assertEqual('COOL');
      expect(result.nextDevices['curtain']).assertEqual('HALF');

      expect(result.record.entries.length).assertEqual(6);
      let applyCount: number = 0;
      let suppressedCount: number = 0;
      for (let i = 0; i < result.record.entries.length; i++) {
        if (result.record.entries[i].status === 'APPLY') {
          applyCount += 1;
        } else if (result.record.entries[i].status === 'SUPPRESSED') {
          suppressedCount += 1;
        }
      }
      expect(applyCount).assertEqual(4);
      expect(suppressedCount).assertEqual(2);

      expect(result.record.executionOrder.length).assertEqual(4);
      expect(result.record.executionOrder[0]).assertEqual(1);
      expect(result.record.executionOrder[1]).assertEqual(2);
      expect(result.record.executionOrder[2]).assertEqual(3);
      expect(result.record.executionOrder[3]).assertEqual(6);
      expect(result.record.deviceChanges.length).assertEqual(4);
      expect(result.record.conflictCount).assertEqual(2);
      expect(result.record.entries[3].seq).assertEqual(4);
      expect(result.record.entries[3].suppressedByRuleId).assertEqual('R3');
      expect(result.record.entries[4].seq).assertEqual(5);
      expect(result.record.entries[4].suppressedByRuleId).assertEqual('R3');
    });

    // T02 正常：双条件 AND 与优先级（场景 B 18/60/100）
    it('T02_doubleConditionAndPriority', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const input: EvaluateInput = makeInput('B', 18, 60, 100,
        cloneRules(DEFAULT_RULES), cloneDevices(DEFAULT_DEVICES), 2000, 'rec-t02');
      const result: EvaluationResult = engine.evaluate(input);

      // conditionTraces 仅覆盖 enabled 规则，且保留未通过项的实测值。
      expect(result.record.conditionTraces.length).assertEqual(7);
      expect(result.record.conditionTraces[4].ruleId).assertEqual('R4');
      expect(result.record.conditionTraces[4].field).assertEqual('temperature');
      expect(result.record.conditionTraces[4].actual).assertEqual(18);
      expect(result.record.conditionTraces[4].passed).assertEqual(true);
      expect(result.record.conditionTraces[5].ruleId).assertEqual('R4');
      expect(result.record.conditionTraces[5].field).assertEqual('illuminance');
      expect(result.record.conditionTraces[5].actual).assertEqual(100);
      expect(result.record.conditionTraces[5].passed).assertEqual(true);

      expect(result.record.conditionTraces[2].ruleId).assertEqual('R3');
      expect(result.record.conditionTraces[2].field).assertEqual('temperature');
      expect(result.record.conditionTraces[2].actual).assertEqual(18);
      expect(result.record.conditionTraces[2].threshold).assertEqual(28);
      expect(result.record.conditionTraces[2].passed).assertEqual(false);
      expect(result.record.conditionTraces[3].ruleId).assertEqual('R3');
      expect(result.record.conditionTraces[3].field).assertEqual('humidity');
      expect(result.record.conditionTraces[3].actual).assertEqual(60);
      expect(result.record.conditionTraces[3].passed).assertEqual(false);

      expect(result.matchedRuleIds.length).assertEqual(2);
      expect(result.matchedRuleIds[0]).assertEqual('R4');
      expect(result.matchedRuleIds[1]).assertEqual('R1');
      expect(result.nextDevices['light']).assertEqual('ON');
      expect(result.record.entries.length).assertEqual(4);
      expect(result.record.executionOrder.length).assertEqual(2);
      expect(result.record.executionOrder[0]).assertEqual(1);
      expect(result.record.executionOrder[1]).assertEqual(2);
      expect(result.record.conflictCount).assertEqual(1);
      expect(result.record.entries[2].seq).assertEqual(3);
      expect(result.record.entries[2].status).assertEqual('NO_CHANGE');
    });

    // T03 正常：日间节能无冲突（场景 C 24/50/1200）
    it('T03_daytimeEnergySaving', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const input: EvaluateInput = makeInput('C', 24, 50, 1200,
        cloneRules(DEFAULT_RULES), cloneDevices(DEFAULT_DEVICES), 3000, 'rec-t03');
      const result: EvaluationResult = engine.evaluate(input);

      expect(result.matchedRuleIds.length).assertEqual(1);
      expect(result.matchedRuleIds[0]).assertEqual('R5');
      expect(result.nextDevices['curtain']).assertEqual('OPEN');
      expect(result.record.deviceChanges.length).assertEqual(1);
      expect(result.record.deviceChanges[0].deviceId).assertEqual('curtain');
      expect(result.record.deviceChanges[0].fromState).assertEqual('CLOSED');
      expect(result.record.deviceChanges[0].toState).assertEqual('OPEN');
      expect(result.record.entries.length).assertEqual(2);
      expect(result.record.entries[0].seq).assertEqual(1);
      expect(result.record.entries[0].deviceId).assertEqual('light');
      expect(result.record.entries[0].status).assertEqual('NO_CHANGE');
      expect(result.record.conflictCount).assertEqual(0);
      expect(result.record.executionOrder.length).assertEqual(1);
      expect(result.record.executionOrder[0]).assertEqual(2);
    });

    // T04 边界：无规则命中（26/55/300）
    it('T04_noRuleMatched', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const devices: DeviceStateMap = cloneDevices(DEFAULT_DEVICES);
      const input: EvaluateInput = makeInput('CUSTOM', 26, 55, 300,
        cloneRules(DEFAULT_RULES), devices, 4000, 'rec-t04');
      const result: EvaluationResult = engine.evaluate(input);

      expect(result.rejected).assertEqual(false);
      expect(result.record.id).assertEqual('rec-t04');
      expect(result.matchedRuleIds.length).assertEqual(0);
      expect(result.record.entries.length).assertEqual(0);
      expect(result.record.deviceChanges.length).assertEqual(0);
      expect(result.record.conflictCount).assertEqual(0);
      expect(result.nextDevices['light']).assertEqual(devices['light']);
      expect(result.nextDevices['fan']).assertEqual(devices['fan']);
      expect(result.nextDevices['ac']).assertEqual(devices['ac']);
      expect(result.nextDevices['curtain']).assertEqual(devices['curtain']);
    });

    // T05 边界：阈值临界值语义（30/70/200）
    it('T05_thresholdBoundarySemantics', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const input: EvaluateInput = makeInput('CUSTOM', 30, 70, 200,
        cloneRules(DEFAULT_RULES), cloneDevices(DEFAULT_DEVICES), 5000, 'rec-t05');
      const result: EvaluationResult = engine.evaluate(input);

      // R1 因 LT 在 200 处为假而不命中；traces[0] 为 R1/illuminance。
      expect(result.record.conditionTraces[0].ruleId).assertEqual('R1');
      expect(result.record.conditionTraces[0].actual).assertEqual(200);
      expect(result.record.conditionTraces[0].passed).assertEqual(false);
      // R2 GTE 30 含等号命中。
      expect(result.record.conditionTraces[1].ruleId).assertEqual('R2');
      expect(result.record.conditionTraces[1].actual).assertEqual(30);
      expect(result.record.conditionTraces[1].passed).assertEqual(true);
      // R3 >=28 与 >=70 均含等号命中。
      expect(result.record.conditionTraces[2].ruleId).assertEqual('R3');
      expect(result.record.conditionTraces[2].passed).assertEqual(true);
      expect(result.record.conditionTraces[3].ruleId).assertEqual('R3');
      expect(result.record.conditionTraces[3].passed).assertEqual(true);

      expect(result.matchedRuleIds.length).assertEqual(2);
      expect(result.matchedRuleIds[0]).assertEqual('R3');
      expect(result.matchedRuleIds[1]).assertEqual('R2');
      expect(result.record.entries.length).assertEqual(5);
      expect(result.record.conflictCount).assertEqual(2);
    });

    // T09 正常：停用规则不参与评估（场景 A + R2 停用）
    it('T09_disabledRuleExcluded', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const rules: Rule[] = cloneRules(DEFAULT_RULES);
      for (let i = 0; i < rules.length; i++) {
        if (rules[i].id === 'R2') {
          rules[i].enabled = false;
        }
      }
      const input: EvaluateInput = makeInput('A', 32, 78, 120,
        rules, cloneDevices(DEFAULT_DEVICES), 6000, 'rec-t09');
      const result: EvaluationResult = engine.evaluate(input);

      expect(result.matchedRuleIds.length).assertEqual(2);
      expect(result.matchedRuleIds[0]).assertEqual('R3');
      expect(result.matchedRuleIds[1]).assertEqual('R1');
      expect(result.record.entries.length).assertEqual(4);
      let applyCount: number = 0;
      for (let i = 0; i < result.record.entries.length; i++) {
        if (result.record.entries[i].status === 'APPLY') {
          applyCount += 1;
        }
      }
      expect(applyCount).assertEqual(4);
      expect(result.record.conflictCount).assertEqual(0);
      expect(result.nextDevices['light']).assertEqual('DIM');
      expect(result.nextDevices['fan']).assertEqual('HIGH');
      expect(result.nextDevices['ac']).assertEqual('COOL');
      expect(result.nextDevices['curtain']).assertEqual('HALF');
    });

    // T12 正常：调整优先级改变裁决（场景 A + R3.priority=20）
    it('T12_priorityChangeAltersDecision', 0, () => {
      const engine: RuleEngine = new RuleEngine();
      const rules: Rule[] = cloneRules(DEFAULT_RULES);
      for (let i = 0; i < rules.length; i++) {
        if (rules[i].id === 'R3') {
          rules[i].priority = 20;
        }
      }
      const input: EvaluateInput = makeInput('A', 32, 78, 120,
        rules, cloneDevices(DEFAULT_DEVICES), 7000, 'rec-t12');
      const result: EvaluationResult = engine.evaluate(input);

      // R2(60) 优先级高于 R3(20)，同设备 ac / fan 由 R2 胜出。
      expect(result.matchedRuleIds.length).assertEqual(3);
      expect(result.matchedRuleIds[0]).assertEqual('R2');
      expect(result.matchedRuleIds[1]).assertEqual('R1');
      expect(result.matchedRuleIds[2]).assertEqual('R3');
      expect(result.nextDevices['fan']).assertEqual('LOW');
      expect(result.nextDevices['ac']).assertEqual('COOL');
      expect(result.nextDevices['light']).assertEqual('DIM');
      expect(result.nextDevices['curtain']).assertEqual('HALF');
      expect(result.record.entries.length).assertEqual(6);
      expect(result.record.conflictCount).assertEqual(2);
      expect(result.record.executionOrder.length).assertEqual(4);
      expect(result.record.executionOrder[0]).assertEqual(1);
      expect(result.record.executionOrder[1]).assertEqual(2);
      expect(result.record.executionOrder[2]).assertEqual(3);
      expect(result.record.executionOrder[3]).assertEqual(6);
    });
  });
}
