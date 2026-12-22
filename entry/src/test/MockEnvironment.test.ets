/**
 * MockEnvironment.test.ets —— T03 套件：T06 环境越界钳制（边界，1 条）
 * 覆盖：clamp 依次钳到 45/0/95/0；快照全部有限且在 7.2 区间；
 *       NaN 注入 evaluate() → rejected=true、entries=[]、nextDevices 与输入相同；
 *       ViewModel 见 rejected 不追加日志、不写盘、设备不变。
 */

import { describe, it, expect } from '@ohos/hypium';
import {
  AppState,
  DEFAULT_DEVICES,
  DEFAULT_RULES,
  DeviceStateMap,
  ENV_CATALOG,
  EnvSpec,
  EnvironmentSnapshot,
  EvaluateInput,
  EvaluationResult,
  cloneAppState,
  cloneDevices,
  cloneRules,
  createDefaultState,
  isFiniteNumber
} from '../main/ets/model/Models';
import { RuleEngine } from '../main/ets/engine/RuleEngine';
import { MockEnvironmentProvider } from '../main/ets/environment/MockEnvironmentProvider';
import { IStateRepository } from '../main/ets/repository/IStateRepository';
import { DormLinkViewModel } from '../main/ets/viewmodel/DormLinkViewModel';

/** 供 T06 注入 NaN 快照并统计写盘次数的测试替身（不经过 sanitize，直接返回原始状态）。 */
class CountingStateRepository implements IStateRepository {
  saveCount: number = 0;
  private current: AppState;

  constructor(state: AppState) {
    this.current = cloneAppState(state);
  }

  load(): Promise<AppState> {
    return Promise.resolve(cloneAppState(this.current));
  }

  save(state: AppState): Promise<void> {
    this.saveCount += 1;
    this.current = cloneAppState(state);
    return Promise.resolve();
  }

  clearRecords(): Promise<void> {
    this.current.records = [];
    return Promise.resolve();
  }

  readBackup(): Promise<string> {
    return Promise.resolve('');
  }
}

export default function mockEnvironmentTest() {
  describe('mockEnvironment', () => {
    it('T06_environmentClampAndNanReject', 0, async () => {
      // ---------- 1) 越界钳制：45 / 0 / 95 / 0 ----------
      const provider: MockEnvironmentProvider = new MockEnvironmentProvider();
      let snapshot: EnvironmentSnapshot = provider.setField('temperature', 999, 10);
      expect(snapshot.temperature).assertEqual(45);
      snapshot = provider.setField('temperature', -5, 11);
      expect(snapshot.temperature).assertEqual(0);
      snapshot = provider.setField('humidity', 200, 12);
      expect(snapshot.humidity).assertEqual(95);
      snapshot = provider.setField('illuminance', -1, 13);
      expect(snapshot.illuminance).assertEqual(0);

      // 快照全部有限且落在 7.2 区间内
      expect(isFiniteNumber(snapshot.temperature)).assertEqual(true);
      expect(isFiniteNumber(snapshot.humidity)).assertEqual(true);
      expect(isFiniteNumber(snapshot.illuminance)).assertEqual(true);
      const tempSpec: EnvSpec = ENV_CATALOG['temperature'];
      const humSpec: EnvSpec = ENV_CATALOG['humidity'];
      const luxSpec: EnvSpec = ENV_CATALOG['illuminance'];
      expect(snapshot.temperature >= tempSpec.min && snapshot.temperature <= tempSpec.max).assertEqual(true);
      expect(snapshot.humidity >= humSpec.min && snapshot.humidity <= humSpec.max).assertEqual(true);
      expect(snapshot.illuminance >= luxSpec.min && snapshot.illuminance <= luxSpec.max).assertEqual(true);

      // ---------- 2) NaN 注入引擎：rejected=true、entries=[]、nextDevices=输入 ----------
      const nanSnapshot: EnvironmentSnapshot = {
        temperature: NaN,
        humidity: 55,
        illuminance: 300,
        updatedAt: 20
      };
      const devices: DeviceStateMap = cloneDevices(DEFAULT_DEVICES);
      const input: EvaluateInput = {
        snapshot: nanSnapshot,
        rules: cloneRules(DEFAULT_RULES),
        devices: devices,
        sceneId: 'CUSTOM',
        now: 20,
        recordId: 'rec-t06-nan'
      };
      const engine: RuleEngine = new RuleEngine();
      const engineResult: EvaluationResult = engine.evaluate(input);
      expect(engineResult.rejected).assertEqual(true);
      expect(engineResult.record.entries.length).assertEqual(0);
      expect(engineResult.nextDevices['light']).assertEqual(devices['light']);
      expect(engineResult.nextDevices['fan']).assertEqual(devices['fan']);
      expect(engineResult.nextDevices['ac']).assertEqual(devices['ac']);
      expect(engineResult.nextDevices['curtain']).assertEqual(devices['curtain']);

      // ---------- 3) ViewModel 见 rejected：不追加日志、不写盘、设备不变 ----------
      const nanState: AppState = createDefaultState();
      nanState.environment.temperature = NaN;
      const repo: CountingStateRepository = new CountingStateRepository(nanState);
      const vm: DormLinkViewModel = new DormLinkViewModel(repo, new RuleEngine(),
        new MockEnvironmentProvider(), (): number => 500, (): string => 'rec-t06-vm');
      await vm.restore();
      const savesAfterRestore: number = repo.saveCount;
      expect(savesAfterRestore > 0).assertEqual(true);

      await vm.runEvaluation();
      expect(vm.getLastResult().rejected).assertEqual(true);
      expect(vm.getLastResult().record.entries.length).assertEqual(0);
      expect(vm.getState().records.length).assertEqual(0);
      expect(repo.saveCount).assertEqual(savesAfterRestore);
      expect(vm.getState().devices['light']).assertEqual('OFF');
      expect(vm.getState().devices['fan']).assertEqual('OFF');
      expect(vm.getState().devices['ac']).assertEqual('OFF');
      expect(vm.getState().devices['curtain']).assertEqual('CLOSED');
    });
  });
}
