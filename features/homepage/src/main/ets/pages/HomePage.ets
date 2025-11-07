/*
  文件说明：
  首页容器，负责在前台或需要刷新时渲染 TOTP 列表组件（TOTP）。
  使用组件：Column、子组件 TOTP。通过 @Link 接收外层传入的导航栈与刷新/前后台状态。
  生命周期：由外层 Index 统一控制，HomePage 自身无复杂生命周期逻辑。
*/

import { Constants } from "../common/Constants"
import { TOTP } from "../view/TOTPView"

// 首页容器：根据前后台/刷新状态渲染 TOTP 列表
@Component
export struct HomePage {
  @Link pathStack: NavPathStack;
  @Link onForeground: boolean;
  @Link refresh: boolean;

  // 构建：当前实现前后台都渲染同一组件，便于后续拓展节流/暂停逻辑
  build() {
    Column() {
      if (this.onForeground || this.refresh) {
        TOTP({ pathStack: this.pathStack, refresh: this.refresh, onForeground: this.onForeground })
      } else {
        TOTP({ pathStack: this.pathStack, refresh: this.refresh, onForeground: this.onForeground })
      }
    }
    .height(Constants.HOMEPAGE_SIZE)
    .width(Constants.HOMEPAGE_SIZE)
    .padding({ top: $r('app.float.HomePage_padding') })
  }
}
