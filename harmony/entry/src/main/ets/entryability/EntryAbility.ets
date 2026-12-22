import { UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

// 应用入口负责创建主窗口，不承载具体业务逻辑。
export default class EntryAbility extends UIAbility {
  // 主窗口创建完成后加载首页。
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }

  onBackground(): void {
    this.context.eventHub.emit('appBackground');
  }

  // 应用销毁时由系统回收页面资源。
  onDestroy(): void {
  }
}
