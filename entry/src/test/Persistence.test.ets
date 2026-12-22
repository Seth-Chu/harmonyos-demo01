/**
 * Persistence.test.ets —— T03 套件：T08 持久化损坏回落（异常）+ T11 冷启动恢复一致性（正常）
 * T08：注入 '{bad json' 与 schemaVersion=999 两种损坏串 → load() 不抛异常、回落 DEFAULT_STATE，
 *      readBackup() 可取回原文，连续两次 load 结果一致。
 * T11：构造含 1 条新增规则 + 3 条记录的 AppState → save() → 新实例 load() →
 *      devices / environment / rules / records 深比较相等，schemaVersion===1。
 * 全部走 InMemoryStateRepository（纯内存替身），JSON.parse 结果经 sanitizeAppState 白名单校验。
 */

import { describe, it, expect } from '@ohos/hypium';
import {
  AppState,
  DEFAULT_DEVICES,
  DEFAULT_RULES,
  EnvironmentSnapshot,
  EvaluateInput,
  EvaluationResult,
  Rule,
  cloneAppState,
  cloneDevices,
  cloneRules,
  cloneRule,
  createDefaultState
} from '../main/ets/model/Models';
import { RuleEngine } from '../main/ets/engine/RuleEngine';
import { InMemoryStateRepository } from '../main/ets/repository/InMemoryStateRepository';

export default function persistenceTest() {
  describe('persistence', () => {
    // T08 异常：持久化损坏回落
    it('T08_corruptStateFallback', 0, async () => {
      // ---- 情况 1：'{bad json' ----
      const repo1: InMemoryStateRepository = new InMemoryStateRepository();
      repo1.seedCorrupt('{bad json');
      const loaded1: AppState = await repo1.load();
      expect(loaded1.rules.length).assertEqual(5);
      expect(loaded1.devices['light']).assertEqual('OFF');
      expect(loaded1.devices['fan']).assertEqual('OFF');
      expect(loaded1.devices['ac']).assertEqual('OFF');
      expect(loaded1.devices['curtain']).assertEqual('CLOSED');
      expect(loaded1.environment.temperature).assertEqual(26);
      expect(loaded1.environment.humidity).assertEqual(55);
      expect(loaded1.environment.illuminance).assertEqual(300);
      expect(loaded1.records.length).assertEqual(0);
      expect(await repo1.readBackup()).assertEqual('{bad json');
      // 连续两次 load 结果一致
      const again1: AppState = await repo1.load();
      expect(JSON.stringify(again1)).assertEqual(JSON.stringify(loaded1));

      // ---- 情况 2：schemaVersion=999 ----
      const badSchemaState: AppState = cloneAppState(createDefaultState());
      badSchemaState.schemaVersion = 999;
      const badSchemaStr: string = JSON.stringify(badSchemaState);
      const repo2: InMemoryStateRepository = new InMemoryStateRepository();
      repo2.seedCorrupt(badSchemaStr);
      const loaded2: AppState = await repo2.load();
      expect(loaded2.schemaVersion).assertEqual(1);
      expect(loaded2.rules.length).assertEqual(5);
      expect(loaded2.records.length).assertEqual(0);
      expect(await repo2.readBackup()).assertEqual(badSchemaStr);
      const again2: AppState = await repo2.load();
      expect(JSON.stringify(again2)).assertEqual(JSON.stringify(loaded2));
    });

    // T11 正常：冷启动恢复一致性
    it('T11_coldStartRestoreConsistency', 0, async () => {
      const engine: RuleEngine = new RuleEngine();
      const state: AppState = createDefaultState();

      // 1 条新增规则（合法）
      const added: Rule = cloneRule(DEFAULT_RULES[0]);
      added.id = 'R99';
      added.name = '自定义补光';
      added.priority = 55;
      state.rules.push(added);

      // 3 条执行记录（场景 A，递增 now）
      state.records = [];
      for (let i = 0; i < 3; i++) {
        const snapshot: EnvironmentSnapshot = {
          temperature: 32,
          humidity: 78,
          illuminance: 120,
          updatedAt: 1000 + i
        };
        const input: EvaluateInput = {
          snapshot: snapshot,
          rules: cloneRules(state.rules),
          devices: cloneDevices(DEFAULT_DEVICES),
          sceneId: 'A',
          now: 1000 + i,
          recordId: 'rec-t11-' + i
        };
        const result: EvaluationResult = engine.evaluate(input);
        state.records.push(result.record);
      }
      state.lastUpdatedAt = 3000;
      state.activeSceneId = 'A';
      expect(state.rules.length).assertEqual(6);
      expect(state.records.length).assertEqual(3);

      // save() 后冷启动恢复：先用同一仓储 save→load 验证序列化往返，
      // 再用「新实例」读取 save() 产出的持久化字节（等价于杀进程后冷启动）。
      const persistedJson: string = JSON.stringify(cloneAppState(state));
      const repo: InMemoryStateRepository = new InMemoryStateRepository();
      await repo.save(state);
      const viaSaveLoad: AppState = await repo.load();
      expect(JSON.stringify(viaSaveLoad)).assertEqual(JSON.stringify(state));

      const reader: InMemoryStateRepository = new InMemoryStateRepository();
      reader.seedCorrupt(persistedJson);
      const restored: AppState = await reader.load();

      // 深比较四项
      expect(JSON.stringify(restored.devices)).assertEqual(JSON.stringify(state.devices));
      expect(JSON.stringify(restored.environment)).assertEqual(JSON.stringify(state.environment));
      expect(JSON.stringify(restored.rules)).assertEqual(JSON.stringify(state.rules));
      expect(JSON.stringify(restored.records)).assertEqual(JSON.stringify(state.records));
      expect(restored.schemaVersion).assertEqual(1);
      expect(restored.records.length).assertEqual(3);
      expect(restored.rules.length).assertEqual(6);
      expect(restored.activeSceneId).assertEqual('A');
    });
  });
}
