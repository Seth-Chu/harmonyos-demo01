/**
 * IStateRepository.ets
 * M4 持久化抽象：纯接口，零系统依赖、零装饰器。
 * T04 的 StateRepository.ets（唯一含 Kit 依赖的实现）与本文件的
 * InMemoryStateRepository.ets（测试替身）均实现此接口。
 * PRD 5.2 的四个签名逐字不变。
 */

import {
  AppState,
  sanitizeAppState as sanitizeAppStateFromModels
} from '../model/Models';

/**
 * JSON.parse 结果的白名单反序列化入口（纯函数）。
 * 按架构设计放在本文件，供 T04 的 StateRepository.ets 与
 * InMemoryStateRepository.ets 共用；唯一实现位于 Models.ets，此处仅转发，
 * 避免出现两份不一致的校验逻辑。
 */
export function sanitizeAppState(raw: string): AppState | null {
  return sanitizeAppStateFromModels(raw);
}

export interface IStateRepository {
  /** 读取状态；空串返回 DEFAULT_STATE 深拷贝，破损串回落默认并记录备份。 */
  load(): Promise<AppState>;
  /** 写入状态；实现方须先裁剪 records 至 MAX_RECORDS 再序列化。 */
  save(state: AppState): Promise<void>;
  /** 清空历史日志。 */
  clearRecords(): Promise<void>;
  /** 读取最近一次解析失败的原始串，正常恢复时为空串。 */
  readBackup(): Promise<string>;
}
