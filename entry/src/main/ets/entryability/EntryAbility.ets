import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, 'HeadCount', 'Ability onCreate');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, 'HeadCount', 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      try {
        windowStage.getMainWindowSync().setWindowSystemBarProperties({
          statusBarContentColor: '#000000'
        });
      } catch (e) {
        hilog.warn(0x0000, 'HeadCount', 'setWindowSystemBarProperties skipped');
      }
    });
  }
}
