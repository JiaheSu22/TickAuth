import { Want, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG = "JumpToApp"

export class JumpToApp {
  private context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  public app(bundleName: string, abilityName: string, uri?: string) {
    let want: Want = {
      bundleName: bundleName,
      abilityName: abilityName,
      uri: uri
    };
    hilog.debug(Constants.DOMAIN, TAG, "app: Jump to %{public}s, abilityName: %{public}s, uri: %{public}s", bundleName, abilityName, uri)
    this.context.startAbility(want);
  }

  public browser(uriContent: string) {
    let want: Want = {
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: uriContent
    };
    hilog.debug(Constants.DOMAIN, TAG, "browser: Jump to Browser")
    this.context.startAbility(want)
  }
}