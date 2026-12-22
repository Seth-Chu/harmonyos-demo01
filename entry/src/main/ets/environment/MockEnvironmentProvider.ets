/**
 * MockEnvironmentProvider.ets
 * M3 纯内存环境数据源：零系统依赖、零装饰器，通过构造函数注入 ViewModel。
 * 所有越界值按 ENV_CATALOG 区间钳制；非有限值回落默认值（EX-01 的 Mock 路径）。
 */

import {
  DEFAULT_ENVIRONMENT,
  EnvField,
  EnvironmentSnapshot,
  PRESET_SCENES,
  PresetScene,
  cloneEnvironment,
  clampValue
} from '../model/Models';

export class MockEnvironmentProvider {
  private snapshot: EnvironmentSnapshot = cloneEnvironment(DEFAULT_ENVIRONMENT);

  /** 取环境快照副本，避免外部改动内部状态。 */
  getSnapshot(): EnvironmentSnapshot {
    return cloneEnvironment(this.snapshot);
  }

  /** 供 ViewModel.restore() 同步恢复后的环境，保持纯内存替身可注入。 */
  setSnapshot(snapshot: EnvironmentSnapshot): EnvironmentSnapshot {
    this.snapshot = cloneEnvironment(snapshot);
    return this.getSnapshot();
  }

  /** 按字段区间钳制。 */
  clamp(field: EnvField, value: number): number {
    return clampValue(field, value);
  }

  /** 设置单个环境字段并刷新 updatedAt，返回钳制后的快照副本。 */
  setField(field: EnvField, value: number, now: number): EnvironmentSnapshot {
    const clamped: number = this.clamp(field, value);
    if (field === 'temperature') {
      this.snapshot.temperature = clamped;
    } else if (field === 'humidity') {
      this.snapshot.humidity = clamped;
    } else if (field === 'illuminance') {
      this.snapshot.illuminance = clamped;
    }
    this.snapshot.updatedAt = now;
    return this.getSnapshot();
  }

  /** 加载预置场景；CUSTOM 或未知 id 沿用当前数值，仅刷新 updatedAt。 */
  loadPreset(sceneId: string, now: number): EnvironmentSnapshot {
    for (let i = 0; i < PRESET_SCENES.length; i++) {
      const scene: PresetScene = PRESET_SCENES[i];
      if (scene.id === sceneId) {
        this.snapshot.temperature = this.clamp('temperature', scene.snapshot.temperature);
        this.snapshot.humidity = this.clamp('humidity', scene.snapshot.humidity);
        this.snapshot.illuminance = this.clamp('illuminance', scene.snapshot.illuminance);
        this.snapshot.updatedAt = now;
        return this.getSnapshot();
      }
    }
    this.snapshot.updatedAt = now;
    return this.getSnapshot();
  }

  /** 恢复默认环境。 */
  reset(now: number): EnvironmentSnapshot {
    this.snapshot = cloneEnvironment(DEFAULT_ENVIRONMENT);
    this.snapshot.updatedAt = now;
    return this.getSnapshot();
  }
}
