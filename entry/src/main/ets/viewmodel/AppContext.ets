/**
 * AppContext.ets
 * M5 模块级单例：全局持有唯一的 DormLinkViewModel 实例。
 * 零系统依赖、零装饰器；EntryAbility 在 bootstrap 中 setViewModel，
 * 各 UI 页面通过 getViewModel 取得同一实例（SSOT）。
 */

import { DormLinkViewModel } from './DormLinkViewModel';

let current: DormLinkViewModel | undefined = undefined;

/** 装配全局唯一的 ViewModel。 */
export function setViewModel(vm: DormLinkViewModel): void {
  current = vm;
}

/** 读取全局 ViewModel；未装配时抛出明确错误，避免静默使用空状态。 */
export function getViewModel(): DormLinkViewModel {
  const vm: DormLinkViewModel | undefined = current;
  if (vm === undefined) {
    throw new Error('DormLinkViewModel 尚未装配，请先调用 setViewModel()');
  }
  return vm;
}

/** 是否已装配，便于加载态门禁判断。 */
export function hasViewModel(): boolean {
  return current !== undefined;
}

/** 与类图命名一致的静态门面，内部委托同一模块级单例，不产生第二份实现。 */
export class AppContext {
  static setViewModel(vm: DormLinkViewModel): void {
    setViewModel(vm);
  }

  static getViewModel(): DormLinkViewModel {
    return getViewModel();
  }
}
