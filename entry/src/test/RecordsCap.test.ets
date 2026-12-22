/**
 * RecordsCap.test.ets —— T03 套件：T10 日志容量上限 FIFO（边界，1 条）
 * 连续 205 次 runEvaluation（相同场景 A 输入、递增 now），
 * 断言 AppState.records 被裁剪到 200 条、最早 5 条被淘汰、最新一条 timestamp 最大、
 * 裁剪后 entries 内容完整（场景 A 每条 6 条日志、3 条命中）。
 */

import { describe, it, expect } from '@ohos/hypium';
import { AppState, ExecutionRecord, createDefaultState } from '../main/ets/model/Models';
import { RuleEngine } from '../main/ets/engine/RuleEngine';
import { MockEnvironmentProvider } from '../main/ets/environment/MockEnvironmentProvider';
import { IStateRepository } from '../main/ets/repository/IStateRepository';
import { DormLinkViewModel } from '../main/ets/viewmodel/DormLinkViewModel';

/** 轻量替身：只统计写盘次数，不做 JSON 序列化，保证 205 次评估测试运行快且聚焦 records 裁剪。 */
class CountingOnlyRepository implements IStateRepository {
  saveCount: number = 0;

  load(): Promise<AppState> {
    return Promise.resolve(createDefaultState());
  }

  save(state: AppState): Promise<void> {
    this.saveCount += 1;
    return Promise.resolve();
  }

  clearRecords(): Promise<void> {
    return Promise.resolve();
  }

  readBackup(): Promise<string> {
    return Promise.resolve('');
  }
}

export default function recordsCapTest() {
  describe('recordsCap', () => {
    it('T10_recordsFifoCap', 0, async () => {
      let nowCounter: number = 0;
      const clock = (): number => {
        nowCounter += 100;
        return nowCounter;
      };
      let idCounter: number = 0;
      const idGen = (): string => {
        idCounter += 1;
        return 'rec-' + idCounter;
      };

      const repo: CountingOnlyRepository = new CountingOnlyRepository();
      const vm: DormLinkViewModel = new DormLinkViewModel(repo, new RuleEngine(),
        new MockEnvironmentProvider(), clock, idGen);

      // 场景 A：32/78/120，重置设备到默认态（此时 clock 消耗一次 → now=100）。
      vm.selectScene('A', true);

      // 连续 205 次评估，now 递增（eval#k 的 now = 100 + 100k）。
      const totalRuns: number = 205;
      for (let i = 0; i < totalRuns; i++) {
        await vm.runEvaluation();
      }

      const state: AppState = vm.getState();
      const records: ExecutionRecord[] = state.records;

      // 1) 容量上限
      expect(records.length).assertEqual(200);
      // 2) 最早 5 条（rec-1..rec-5）被淘汰，首条为 rec-6
      expect(records[0].id).assertEqual('rec-6');
      expect(records[0].timestamp).assertEqual(700);
      // 3) 最新一条为最后一次评估，timestamp 最大
      expect(records[records.length - 1].id).assertEqual('rec-205');
      expect(records[records.length - 1].timestamp).assertEqual(20600);
      expect(records[records.length - 1].timestamp > records[0].timestamp).assertEqual(true);
      // 4) 裁剪后 entries 内容完整（场景 A：3 条命中、6 条日志、2 处冲突）
      expect(records[records.length - 1].entries.length).assertEqual(6);
      expect(records[records.length - 1].matchedRuleIds.length).assertEqual(3);
      expect(records[records.length - 1].conflictCount).assertEqual(2);
      // 首条保留记录同样结构完整
      expect(records[0].entries.length).assertEqual(6);
      expect(records[0].matchedRuleIds.length).assertEqual(3);
      // 写盘次数 = selectScene 一次 + 205 次评估各一次
      expect(repo.saveCount).assertEqual(totalRuns + 1);
    });
  });
}
