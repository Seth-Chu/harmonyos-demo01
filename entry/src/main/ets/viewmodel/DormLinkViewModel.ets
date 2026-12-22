/**
 * DormLinkViewModel.ets
 * M5 无装饰器纯类：应用唯一权威状态（SSOT）的持有者与全部业务用例的编排者。
 * 零系统依赖，通过构造函数注入 repo / engine / env / clock / idGen，
 * 因此 Local Unit Test 可在无 ArkUI、无 Kit 运行时完整驱动。
 *
 * Q3：同步改内存 + pendingSave 串行异步写盘链 + flush() 兜底；
 *     runEvaluation / restore / clearRecords 均为 Promise<void> 并 await 落盘。
 * Q5/Q6：DEFAULT_RULES 与 lastUpdatedAt 时间戳常量为 0，首次启动由注入 clock 填充。
 * Q9：P1 手动控制只改设备态，不产生 ExecutionRecord。
 */

import {
  AppState,
  DEFAULT_DEVICES,
  EnvField,
  EvaluationResult,
  EvaluateInput,
  Rule,
  capRecords,
  cloneAppState,
  cloneDevices,
  cloneEnvironment,
  cloneEvaluationResult,
  cloneExecutionRecord,
  cloneRule,
  cloneRules,
  createDefaultState,
  createEmptyResult,
  isValidDeviceId,
  isValidDeviceState
} from '../model/Models';
import { RuleEngine } from '../engine/RuleEngine';
import { MockEnvironmentProvider } from '../environment/MockEnvironmentProvider';
import { IStateRepository } from '../repository/IStateRepository';

export class DormLinkViewModel {
  private state: AppState = createDefaultState();
  private lastResult: EvaluationResult = createEmptyResult();
  private repo: IStateRepository;
  private engine: RuleEngine;
  private env: MockEnvironmentProvider;
  private clock: () => number;
  private idGen: () => string;
  private pendingSave: Promise<void> = Promise.resolve();
  private restoreFallback: boolean = false;

  constructor(repo: IStateRepository,
              engine: RuleEngine,
              env: MockEnvironmentProvider,
              clock: () => number,
              idGen: () => string) {
    this.repo = repo;
    this.engine = engine;
    this.env = env;
    this.clock = clock;
    this.idGen = idGen;
  }

  /**
   * 冷启动恢复：await 读取状态 → 通过 readBackup 判定是否回落 → 补齐 0 时间戳 → await 落盘。
   * 必须在渲染业务页之前完成（B5 / EX-04）。
   */
  async restore(): Promise<void> {
    const loaded: AppState = await this.repo.load();
    const backup: string = await this.repo.readBackup();
    this.restoreFallback = backup.length > 0;

    const now: number = this.clock();
    const state: AppState = cloneAppState(loaded);
    if (state.lastUpdatedAt === 0) {
      state.lastUpdatedAt = now;
    }
    if (state.environment.updatedAt === 0) {
      state.environment.updatedAt = now;
    }
    for (let i = 0; i < state.rules.length; i++) {
      if (state.rules[i].createdAt === 0) {
        state.rules[i].createdAt = now;
      }
      if (state.rules[i].updatedAt === 0) {
        state.rules[i].updatedAt = now;
      }
    }

    this.state = state;
    this.env.setSnapshot(this.state.environment);
    await this.persistNow();
  }

  /** 环境滑杆提交：同步改内存，串行异步写盘。 */
  onEnvChange(field: EnvField, value: number): void {
    const now: number = this.clock();
    const snapshot = this.env.setField(field, value, now);
    const state: AppState = cloneAppState(this.state);
    state.environment = cloneEnvironment(snapshot);
    state.lastUpdatedAt = now;
    this.state = state;
    this.enqueuePersist();
  }

  /**
   * 执行一次评估：now / recordId 由注入函数提供并透传给纯引擎。
   * 非法快照（rejected=true）不追加 records、不写盘、设备不变。
   */
  async runEvaluation(): Promise<void> {
    const now: number = this.clock();
    const recordId: string = this.idGen();
    const input: EvaluateInput = {
      snapshot: cloneEnvironment(this.state.environment),
      rules: cloneRules(this.state.rules),
      devices: cloneDevices(this.state.devices),
      sceneId: this.state.activeSceneId,
      now: now,
      recordId: recordId
    };
    const result: EvaluationResult = this.engine.evaluate(input);
    this.lastResult = result;
    if (result.rejected) {
      return;
    }

    const state: AppState = cloneAppState(this.state);
    state.devices = cloneDevices(result.nextDevices);
    state.records.push(cloneExecutionRecord(result.record));
    state.records = capRecords(state.records);
    state.lastUpdatedAt = now;
    this.state = state;
    await this.persistNow();
  }

  /** 新增或更新规则；先做白名单校验，非法规则不入库。 */
  saveRule(rule: Rule): void {
    if (!this.engine.validateRule(rule).valid) {
      return;
    }
    const now: number = this.clock();
    const incoming: Rule = cloneRule(rule);
    incoming.updatedAt = now;
    const state: AppState = cloneAppState(this.state);
    let replaced: boolean = false;
    for (let i = 0; i < state.rules.length; i++) {
      if (state.rules[i].id === incoming.id) {
        incoming.createdAt = state.rules[i].createdAt;
        state.rules[i] = incoming;
        replaced = true;
        break;
      }
    }
    if (!replaced) {
      incoming.createdAt = now;
      state.rules.push(incoming);
    }
    state.lastUpdatedAt = now;
    this.state = state;
    this.enqueuePersist();
  }

  deleteRule(id: string): void {
    const state: AppState = cloneAppState(this.state);
    const kept: Rule[] = [];
    for (let i = 0; i < state.rules.length; i++) {
      if (state.rules[i].id !== id) {
        kept.push(state.rules[i]);
      }
    }
    state.rules = kept;
    state.lastUpdatedAt = this.clock();
    this.state = state;
    this.enqueuePersist();
  }

  toggleRule(id: string, enabled: boolean): void {
    const now: number = this.clock();
    const state: AppState = cloneAppState(this.state);
    for (let i = 0; i < state.rules.length; i++) {
      if (state.rules[i].id === id) {
        state.rules[i].enabled = enabled;
        state.rules[i].updatedAt = now;
      }
    }
    state.lastUpdatedAt = now;
    this.state = state;
    this.enqueuePersist();
  }

  /** 场景选择：默认 resetDevices=true；历史 records 保留不清空。 */
  selectScene(sceneId: string, resetDevices: boolean = true): void {
    const now: number = this.clock();
    const snapshot = this.env.loadPreset(sceneId, now);
    const state: AppState = cloneAppState(this.state);
    state.environment = cloneEnvironment(snapshot);
    state.activeSceneId = sceneId;
    if (resetDevices) {
      state.devices = cloneDevices(DEFAULT_DEVICES);
    }
    state.lastUpdatedAt = now;
    this.state = state;
    this.enqueuePersist();
  }

  /** 清空历史日志：await 仓储清空后再 await 写回当前状态。 */
  async clearRecords(): Promise<void> {
    await this.repo.clearRecords();
    const state: AppState = cloneAppState(this.state);
    state.records = [];
    state.lastUpdatedAt = this.clock();
    this.state = state;
    await this.persistNow();
  }

  /** 手动控制设备：仅改内存设备态，绝不产生 ExecutionRecord（Q9）。 */
  setManualDevice(deviceId: string, targetState: string): void {
    if (!isValidDeviceId(deviceId) || !isValidDeviceState(deviceId, targetState)) {
      return;
    }
    const state: AppState = cloneAppState(this.state);
    state.devices[deviceId] = targetState;
    state.lastUpdatedAt = this.clock();
    this.state = state;
    this.enqueuePersist();
  }

  /** 返回状态副本，防止外部直接改动 SSOT。 */
  getState(): AppState {
    return cloneAppState(this.state);
  }

  getLastResult(): EvaluationResult {
    return cloneEvaluationResult(this.lastResult);
  }

  didRestoreFallback(): boolean {
    return this.restoreFallback;
  }

  /** 兜底：等待串行写盘链全部完成，供 Ability.onBackground() 调用。 */
  async flush(): Promise<void> {
    await this.pendingSave;
  }

  /** 同步操作只入队，不 await；串行链保证写盘顺序与内存顺序一致。 */
  private enqueuePersist(): void {
    const snapshot: AppState = cloneAppState(this.state);
    this.pendingSave = this.pendingSave
      .then((): Promise<void> => this.repo.save(snapshot))
      .catch((): void => {
        return;
      });
  }

  /** 关键路径：入队后立即 await，先落盘再向 UI 反馈。 */
  private async persistNow(): Promise<void> {
    this.enqueuePersist();
    await this.pendingSave;
  }
}
