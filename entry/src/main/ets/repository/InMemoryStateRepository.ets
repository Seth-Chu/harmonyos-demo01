/**
 * InMemoryStateRepository.ets
 * M4 纯内存测试替身：零系统依赖、零装饰器。
 * 用字符串字段模拟 Preferences 的 JSON 存储，供 Local Unit Test 验证
 * 首次启动默认态、正常恢复、破损回落、备份留档、records 上限与清空日志。
 */

import {
  AppState,
  cloneAppState,
  createDefaultState
} from '../model/Models';
import { IStateRepository, sanitizeAppState } from './IStateRepository';

export class InMemoryStateRepository implements IStateRepository {
  private stored: string = '';
  private backup: string = '';

  /** 注入任意原始串（合法或破损），用于模拟启动时的持久化内容。 */
  seedCorrupt(raw: string): void {
    this.stored = raw;
    this.backup = '';
  }

  async load(): Promise<AppState> {
    if (this.stored.length === 0) {
      const initial: AppState = createDefaultState();
      this.stored = JSON.stringify(cloneAppState(initial));
      this.backup = '';
      return cloneAppState(initial);
    }
    const restored: AppState | null = sanitizeAppState(this.stored);
    if (restored === null) {
      this.backup = this.stored;
      const fallback: AppState = createDefaultState();
      this.stored = JSON.stringify(cloneAppState(fallback));
      return cloneAppState(fallback);
    }
    this.backup = '';
    this.stored = JSON.stringify(cloneAppState(restored));
    return cloneAppState(restored);
  }

  async save(state: AppState): Promise<void> {
    // cloneAppState 内部已按 MAX_RECORDS 裁剪 records（B9）。
    this.stored = JSON.stringify(cloneAppState(state));
  }

  async clearRecords(): Promise<void> {
    const base: AppState | null = this.stored.length === 0
      ? createDefaultState()
      : sanitizeAppState(this.stored);
    const next: AppState = base === null ? createDefaultState() : cloneAppState(base);
    next.records = [];
    this.stored = JSON.stringify(next);
  }

  async readBackup(): Promise<string> {
    return this.backup;
  }
}
