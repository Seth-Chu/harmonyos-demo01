/**
 * EntryAbility.ets
 * 应用装配与生命周期（M8）。
 *
 * 冷启动门禁（B5 / EX-04）：
 *   onWindowStageCreate 先置 AppStorage.isReady=false → 加载 Index（只渲染加载态）
 *   → loadContent 成功回调里 void bootstrap()（因 onWindowStageCreate 不能是 async）
 *   → await vm.restore() 完成 → 写 isReady=true → Index 才做一次性 hydrate 渲染业务内容。
 * 由此保证「恢复完成前不渲染业务内容」，不会先闪默认态再被覆盖，更不会把默认态回写磁盘。
 *
 * 兜底（EX-06）：onBackground() 中 void flush()，等待串行写盘链收尾。
 */

import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { promptAction, window } from '@kit.ArkUI';
import { MockEnvironmentProvider } from '../environment/MockEnvironmentProvider';
import { RuleEngine } from '../engine/RuleEngine';
import { InMemoryStateRepository } from '../repository/InMemoryStateRepository';
import { StateRepository } from '../repository/StateRepository';
import { DormLinkViewModel } from '../viewmodel/DormLinkViewModel';
import { getViewModel, hasViewModel, setViewModel } from '../viewmodel/AppContext';

const DOMAIN: number = 0x0000;
const TAG: string = 'DormLinkAbility';

export default class EntryAbility extends UIAbility {
  private mainWindowStage: window.WindowStage | undefined = undefined;
  private recordSeq: number = 0;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 门禁：先置 false，Index 只渲染加载态，杜绝默认态闪现。
    AppStorage.setOrCreate('isReady', false);
    AppStorage.setOrCreate('restoreFallback', false);
    this.mainWindowStage = windowStage;

    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        // 加载失败也必须放行，避免永久停留在加载态。
        AppStorage.setOrCreate('isReady', true);
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading the content.');
      // onWindowStageCreate 不能声明为 async，故以 void 包装异步装配流程。
      void this.bootstrap();
    });

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
  }

  /**
   * 冷启动装配：构造仓储 → 注入 VM 单例 → await restore() → 置 isReady=true。
   * restore() 内部已 await 落盘，返回即代表状态可用。
   */
  private async bootstrap(): Promise<void> {
    try {
      const repo: StateRepository = new StateRepository(this.context);
      const vm: DormLinkViewModel = new DormLinkViewModel(
        repo,
        new RuleEngine(),
        new MockEnvironmentProvider(),
        (): number => Date.now(),
        this.createIdGen()
      );
      setViewModel(vm);
      await vm.restore();

      const fallback: boolean = vm.didRestoreFallback();
      AppStorage.setOrCreate('restoreFallback', fallback);
      AppStorage.setOrCreate('isReady', true);
      if (fallback) {
        this.showToast('数据异常，已恢复默认配置');
      }
      hilog.info(DOMAIN, TAG, 'bootstrap finished, fallback=%{public}s', fallback ? 'true' : 'false');
    } catch (err) {
      // 极端异常：仍需放行 UI，并以内存态 VM 兜底，避免页面拿不到单例而崩溃。
      hilog.error(DOMAIN, TAG, 'bootstrap failed: %{public}s', JSON.stringify(err));
      await this.installFallbackViewModel();
      AppStorage.setOrCreate('restoreFallback', true);
      AppStorage.setOrCreate('isReady', true);
      this.showToast('数据异常，已恢复默认配置');
    }
  }

  /** 末位兜底：Preferences 完全不可用时改用纯内存替身，保证应用可交互。 */
  private async installFallbackViewModel(): Promise<void> {
    try {
      if (hasViewModel()) {
        return;
      }
      const repo: InMemoryStateRepository = new InMemoryStateRepository();
      const vm: DormLinkViewModel = new DormLinkViewModel(
        repo,
        new RuleEngine(),
        new MockEnvironmentProvider(),
        (): number => Date.now(),
        this.createIdGen()
      );
      setViewModel(vm);
      await vm.restore();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'installFallbackViewModel failed: %{public}s', JSON.stringify(err));
    }
  }

  /** 记录 id 生成器：注入 ViewModel，保证引擎保持纯函数不取随机数。 */
  private createIdGen(): () => string {
    return (): string => {
      this.recordSeq += 1;
      return 'rec-' + Date.now().toString() + '-' + this.recordSeq.toString();
    };
  }

  private showToast(message: string): void {
    const stage: window.WindowStage | undefined = this.mainWindowStage;
    if (stage === undefined) {
      return;
    }
    try {
      const options: promptAction.ShowToastOptions = { message: message, duration: 2000 };
      stage.getMainWindowSync().getUIContext().getPromptAction().showToast(options);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'showToast failed: %{public}s', JSON.stringify(err));
    }
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onBackground');
    // 兜底写盘：等待串行链收尾（EX-06）。
    void this.flushPending();
  }

  private async flushPending(): Promise<void> {
    try {
      if (hasViewModel()) {
        await getViewModel().flush();
        hilog.info(DOMAIN, TAG, '%{public}s', 'pending save flushed');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'flush failed: %{public}s', JSON.stringify(err));
    }
  }
}
