/*
  文件说明：
  本文件定义应用的入口页面组件（@Entry）。该组件是整个 ArkUI 界面的单根容器，
  使用 Navigation + Tabs 组织“首页/设置”等页面，并管理新增密钥的入口（扫码/手动）。
  主要使用组件：Navigation、Tabs、CustomDialog、Preference（偏好）、hilog（日志）。
  生命周期：onPageShow/onPageHide 控制前后台状态；build 返回单一根容器满足编译要求。
*/

import { common } from '@kit.AbilityKit';
import { promptAction, SelectDialog, SymbolGlyphModifier } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { CustomDialog_disclaimer } from '../uicomponent/Disclaimer'
import { HomePage, NoKeyInJSON } from "homepage"
import { Settings } from "settings"
import { Statistics } from "statistics"
import { WriteToJson, Logger, Preference, CatchSecretByScan, ISecretItem } from "utils"
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';
import { CustomDialog_editSecret } from "uicomponent"


const TAG: string = "Index"
const logger = new Logger(getContext(this))

// 入口页面组件：作为应用的根界面容器，内部使用 Navigation + Tabs 构建底部导航。
// 生命周期：由 ArkUI 框架创建；本组件作为 @Entry 将承载应用的单根 UI 树。
@Entry
@Component
  struct Index {
  @Provide("pathStack") pathStack: NavPathStack = new NavPathStack();;
  @LocalStorageLink("hasKey") hasKey: boolean = false;
  @LocalStorageLink("refresh") refresh: boolean = false;
  @State CustomDialog_editTOTPItemIsClosed: boolean = false;
  @State alias: string = "";
  @State secret: string = "";
  @State digit: number = 6;
  @State timeStep: number = 30;
  @State algorithm: string = "SHA1";
  @State rawSecretParam: string = "";
  @State useDefault: boolean = false;
  @State currentIndex: number = 0;
  @State onForeground: boolean = false;
  @State isConfirm: boolean = false;


  // 弹窗控制器
  // 新增验证码入口的选择弹窗（扫码或手动输入）。
  dialogControllerList: CustomDialogController = new CustomDialogController({
    builder: SelectDialog({
      title: '请选择一种添加方式',
      selectedIndex: 3,
      confirm: {
        value: '取消',
        action: () => {
          hilog.debug(Constants.DOMAIN, TAG, "dialogControllerList: CANCEL button has been clicked.")
        },
      },
      radioContent: [
        this.addTOTPKeyByScan(),
        this.addTOTPKeyByInput()
      ]
    })
  })


  disclaimer: CustomDialogController = new CustomDialogController({
    builder: CustomDialog_disclaimer(
      {
        cancel: () => {
          this.context.terminateSelf();
        },

        confirm: () => {
          this.preferences.put("disclaimerIsConfirm", true);
        }
      }),

    customStyle: true,

    onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
      hilog.debug(Constants.DOMAIN, TAG, "disclaimer: User try to exit. Action: %{public}s", dismissDialogAction.reason.toString())
    }
  });

  editTOTPItem: CustomDialogController = new CustomDialogController({
    builder: CustomDialog_editSecret(
      {
        cancel: () => {
          this.isConfirm = false;
          this.CustomDialog_editTOTPItemIsClosed = false
        },

        confirm: () => {
          this.isConfirm = true
          this.CustomDialog_editTOTPItemIsClosed = true
        },

        symbol: $r('sys.symbol.square_and_pencil'),
        symbolColor: $r('sys.color.font_primary'),
        title: "请输入您的账户别名",
        content: "该别名将用于为您区分不同的验证码",
        retryContent: "请勿使用相同的账户别名",
        confirmButtonFontColor: $r("sys.color.warning"),
        cancelButtonFontColor: $r("sys.color.brand_font"),
        mode: "edit",

        alias: $alias
      }),

    customStyle: true,

    onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
      hilog.debug(Constants.DOMAIN, TAG, "editTOTPItem: User try to exit. Action: %{public}s", dismissDialogAction.reason.toString())
    }
  });

  newTOTPItem: CustomDialogController = new CustomDialogController({
    builder: CustomDialog_editSecret(
      {
        cancel: () => {
          this.refresh = false;
        },

        confirm: async () => {
          this.hasKey = true
          this.refresh = true
        },

        symbol: $r('sys.symbol.plus_square_on_square'),
        symbolColor: $r('sys.color.font_primary'),
        title: "请输入 TOTP 验证码参数",
        content: "请输入您的账户别名",
        retryContent: "请勿使用相同的账户别名",
        confirmButtonFontColor: $r("sys.color.warning"),
        cancelButtonFontColor: $r("sys.color.brand_font"),
        mode: "new",

        contentSecret: "请输入您的的密钥",

        alias: $alias
      }),

    customStyle: true,

    onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
      hilog.debug(Constants.DOMAIN, TAG, "newTOTPItem: User try to exit. Action: %{public}s", dismissDialogAction.reason.toString())
    }
  });

  // 系统图标
  private plus: SymbolGlyphModifier = new SymbolGlyphModifier($r('sys.symbol.plus'));

  // 初始化必要数据
  private context = getContext(this) as common.UIAbilityContext;
  private writeToJson = new WriteToJson(this.context.filesDir + Constants.SECRET_FILE_DIR)
  private preferences = new Preference(this.context, "Preferences")

  // 标题栏
  // 标题栏构建器：根据当前 Tab 展示"首页/设置/统计"标题。
  @Builder
  Title() {
    Row() {
      if (this.currentIndex === 0) {
        Text($r('app.string.Title')).fontSize(24).fontWeight(FontWeight.Bold)
      } else if (this.currentIndex === 1) {
        Text($r("app.string.Title_Settings")).fontSize(24).fontWeight(FontWeight.Bold)
      } else {
        Text("统计").fontSize(24).fontWeight(FontWeight.Bold)
      }
    }
    .width("30%")
      .height("100%")
      .margin({ left: 18 })
      .justifyContent(FlexAlign.Start)
  }

  // 标题栏右侧操作区：在首页 Tab 显示“+”按钮，打开新增方式弹窗。
  @Builder
  TitleMenuItem() {
    Row() {
      if (this.currentIndex === 0) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(24)
            .fontColor([$r('sys.color.font_primary')])
        }
        .buttonStyle(ButtonStyleMode.NORMAL)
          .size({ width: 40, height: 40 })
          .onClick(() => {
            this.dialogControllerList.open()
          })
      }
    }
    .width("60%")
      .height("100%")
      .margin({ right: 12 })
      .justifyContent(FlexAlign.End)
  };

  // 导航栏
  private tabsController: TabsController = new TabsController()

  // 返回“手动输入”方式的 Sheet 选项：点击后打开新增弹窗。
  private addTOTPKeyByInput(): SheetInfo {
    return {
      title: '手动输入 TOTP 验证码参数',
      action: () => {
        this.newTOTPItem.open();
      }
    };
  }

  // 返回“扫码添加”方式的 Sheet 选项：点击后拉起扫码，解析 otpauth 参数并进入编辑。
  private addTOTPKeyByScan(): SheetInfo {
    return {
      title: '扫码添加',
      action: async () => {
        try {
          hilog.info(Constants.DOMAIN, TAG, "The ADD button was clicked");

          CatchSecretByScan(this.context).then((value) => {
            this.rawSecretParam = value.raw;
            const secretParam = value.SecretParams;
            this.secret = secretParam.secret;
            this.digit = secretParam.digits;
            this.algorithm = secretParam.algorithm;
            this.timeStep = secretParam.period;

            hilog.info(Constants.DOMAIN, TAG, "The SECRET accepted: %{private}s", String(this.alias));

            this.editTOTPItem.open();
            hilog.info(Constants.DOMAIN, TAG, "The editTOTPItem DIALOG opened");
          });

          // 等待用户输入
          while (!this.CustomDialog_editTOTPItemIsClosed) {
            await new Promise<void>(resolve => setTimeout(resolve, 100));
          }

          if (this.isConfirm) {
            hilog.debug(Constants.DOMAIN, TAG, "The edited alias is %{public}s", this.alias);

            await this.writeToJson.write({
              type: "normal",
              alias: this.alias,
              secret: this.secret,
              digit: this.digit,
              timeStep: this.timeStep,
              algorithm: this.algorithm,
              raw: this.rawSecretParam
            });
            hilog.debug(Constants.DOMAIN, TAG, "WriteToJson completed", this.alias);

            // 控制页面刷新
            this.hasKey = true;
            this.refresh = true;
            this.CustomDialog_editTOTPItemIsClosed = false;
            logger.info(Constants.DOMAIN, TAG, "The SECRET(%{public}s) has been added", this.alias);
          }
        } catch (e) {
          const errorMessage = e instanceof Error ? e.message : String(e);
          promptAction.showToast({
            message: `错误：${errorMessage} (${TAG})`,
            duration: 2000
          });
          logger.error(Constants.DOMAIN, TAG, "ADD button: %{public}s", String(e));
        }
      }
    };
  }

  // Tab 图标构建器：统一用 SymbolGlyph，selected 与 normal 资源由调用方传入。
  @Builder tabBuilder(targetIndex: number, selectedIcon: Resource, normalIcon: Resource, title?: Resource) {
    Column() {
      SymbolGlyph(this.currentIndex === targetIndex ? selectedIcon : normalIcon)
        .fontSize($r("app.float.Title"))
      /*Text(title)
        .fontColor(this.currentIndex === targetIndex ? '#1698CE' : '#6B6B6B')
        .fontSize($r("app.float.content"))*/
    }
    .width('100%')
      .height("100%")
      .justifyContent(FlexAlign.Center)
  }

  // 生命周期函数
  // 页面显示生命周期：
  // - 确认是否需要展示免责声明
  // - 读取密钥是否存在以决定首页展示
  async onPageShow(): Promise<void> {
    this.onForeground = true;

    this.preferences.get("disclaimerIsConfirm", false).then((value) => {
      hilog.debug(Constants.DOMAIN, TAG, "The disclaimerIsConfirm is: %{public}s", value.toString())

      if (!value) {
        this.disclaimer.open();
      }
    });



    // 校验 JSON 文件是否存在数据
    try {
      this.hasKey = await this.writeToJson.isExist(undefined, "normal");
    } catch (e) {
      logger.error(Constants.DOMAIN, TAG, "Detect whether to add a key fatal: %{public}s", String(e));
    }


  }

  // 页面隐藏生命周期：标记前后台状态，便于首页刷新逻辑使用。
  onPageHide(): void {
    this.onForeground = false;
  }

  // 单根容器构建：Navigation + Tabs。满足 ArkTS 编译器对 @Entry 的单根要求。
  build() {
    Navigation(this.pathStack) {
      Tabs({ barPosition: BarPosition.End, index: this.currentIndex, controller: this.tabsController }) {
        TabContent() {
          if (this.hasKey) {
            HomePage({ pathStack: this.pathStack, refresh: this.refresh, onForeground: this.onForeground });
          } else {
            NoKeyInJSON({ hasKey: this.hasKey });
          }
        }
        .tabBar(this.tabBuilder(0, $r('sys.symbol.house_fill'), $r('sys.symbol.house')))
          .backgroundColor($r('app.color.background'))
          .padding({ top: 18 });

        TabContent() {
          Settings();
        }
        .tabBar(this.tabBuilder(1, $r('sys.symbol.gearshape_fill'), $r('sys.symbol.gearshape')))
          .backgroundColor($r('app.color.background'));

        TabContent() {
          Statistics({ refresh: this.refresh, onForeground: this.onForeground });
        }
        .tabBar(this.tabBuilder(2, $r('sys.symbol.doc_text_fill'), $r('sys.symbol.doc_text')))
          .backgroundColor($r('app.color.background'));
      }
      .scrollable(false)
        .vertical(false)
        .barMode(BarMode.Fixed)
        .width("100%")
        .height("100%")
        .margin({ top: "3%" })
        .backgroundColor($r('app.color.tabBar'))
        .onChange((index: number) => {
          this.currentIndex = index;
          // 切换到统计Tab时刷新数据
          if (index === 2) {
            this.refresh = true;
            // 延迟重置，确保StatisticsView能够检测到变化
            setTimeout(() => {
              this.refresh = false;
            }, 100);
          }
        });
    }
    .mode(NavigationMode.Auto)
      .title(this.Title(),
        {
          'barStyle': BarStyle.STACK,
          'backgroundColor': $r('app.color.titleBar'),
        }
      )
      .titleMode(NavigationTitleMode.Mini)
      .hideBackButton(true)
      .menus(this.TitleMenuItem())
      .backgroundColor($r('app.color.background'))
  }


}
