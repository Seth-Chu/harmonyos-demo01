/**
 * StateRepository.ets
 * M4 生产实现：基于 Preferences 的持久化仓储。
 *
 * 【本文件是全工程唯一引用 Preferences（ArkData Kit）的位置】
 *
 * 存储约定（与 Models 常量逐字一致）：
 *   文件名 STORAGE_NAME = 'dormlink_state'
 *   主键   STORAGE_KEY  = 'app_state'
 *   备用键 STORAGE_BACKUP_KEY = 'app_state_backup'
 *   schemaVersion = 1
 *
 * 契约：
 *   load()        读主键 → JSON.parse + sanitizeAppState 白名单校验；
 *                 空串 → 落盘 DEFAULT_STATE 并返回；
 *                 破损/schemaVersion≠1 → 原串写入 backup 键 → 回落 DEFAULT_STATE，不抛异常。
 *   save(state)   先 cloneAppState + capRecords（FIFO ≤200）再序列化，
 *                 put 之后 await flush() 才 resolve（先落盘再反馈，EX-06）。
 *   clearRecords() 清空历史日志后落盘。
 *   readBackup()  读 backup 键，无则返回空串。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AppState,
  STORAGE_BACKUP_KEY,
  STORAGE_KEY,
  STORAGE_NAME,
  capRecords,
  cloneAppState,
  createDefaultState
} from '../model/Models';
import { IStateRepository, sanitizeAppState } from './IStateRepository';

const DOMAIN: number = 0x0000;
const TAG: string = 'DormLinkRepository';

export class StateRepository implements IStateRepository {
  private context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  /** 打开（或创建）Preferences 实例。失败时记录日志并抛出，由上层统一回落。 */
  private async openStore(): Promise<preferences.Preferences> {
    const options: preferences.Options = { name: STORAGE_NAME };
    try {
      const store: preferences.Preferences = await preferences.getPreferences(this.context, options);
      return store;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'openStore failed: %{public}s', JSON.stringify(err));
      throw err as Error;
    }
  }

  /** 读取主键原始串；不存在或类型不符时返回空串。 */
  private async readRaw(store: preferences.Preferences): Promise<string> {
    try {
      const value: preferences.ValueType = await store.get(STORAGE_KEY, '');
      return typeof value === 'string' ? value : '';
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'readRaw failed: %{public}s', JSON.stringify(err));
      return '';
    }
  }

  /**
   * 写入状态：先按 MAX_RECORDS 裁剪，再序列化、put、flush。
   * 必须以 flush 完成作为 resolve 时机，否则进程被杀会丢数据。
   */
  private async writeState(store: preferences.Preferences, state: AppState): Promise<void> {
    const copy: AppState = cloneAppState(state);
    copy.records = capRecords(copy.records);
    const json: string = JSON.stringify(copy);
    try {
      await store.put(STORAGE_KEY, json);
      await store.flush();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'writeState failed: %{public}s', JSON.stringify(err));
      throw err as Error;
    }
  }

  /** 读取状态；任何异常都不向外抛，统一回落默认态。 */
  async load(): Promise<AppState> {
    try {
      const store: preferences.Preferences = await this.openStore();
      const raw: string = await this.readRaw(store);

      // 首次启动：无持久化内容 → 落盘默认态后返回
      if (raw.length === 0) {
        const initial: AppState = createDefaultState();
        await this.writeState(store, initial);
        return createDefaultState();
      }

      // 有原始串：白名单校验，禁止直接 as AppState 信任
      const parsed: AppState | null = sanitizeAppState(raw);
      if (parsed === null) {
        // 破损或 schemaVersion 不符：保留原串供排查，回落默认态
        await store.put(STORAGE_BACKUP_KEY, raw);
        await store.flush();
        const fallback: AppState = createDefaultState();
        await this.writeState(store, fallback);
        hilog.warn(DOMAIN, TAG, '%{public}s', 'state corrupted, fallback to default');
        return createDefaultState();
      }

      // 合法：再确保 records 满足上限后返回
      const restored: AppState = cloneAppState(parsed);
      restored.records = capRecords(restored.records);
      return restored;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'load failed: %{public}s', JSON.stringify(err));
      return createDefaultState();
    }
  }

  async save(state: AppState): Promise<void> {
    try {
      const store: preferences.Preferences = await this.openStore();
      await this.writeState(store, state);
    } catch (err) {
      // 写盘失败不阻断内存态与 UI（EX-06）；下次 flush/onBackground 会再次尝试。
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(err));
    }
  }

  /** 清空历史日志（保留规则/设备/环境），并落盘。 */
  async clearRecords(): Promise<void> {
    const current: AppState = await this.load();
    current.records = [];
    await this.save(current);
  }

  async readBackup(): Promise<string> {
    try {
      const store: preferences.Preferences = await this.openStore();
      const value: preferences.ValueType = await store.get(STORAGE_BACKUP_KEY, '');
      return typeof value === 'string' ? value : '';
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'readBackup failed: %{public}s', JSON.stringify(err));
      return '';
    }
  }
}
