import { common } from '@kit.AbilityKit';
import { promptAction, SelectDialog, SymbolGlyphModifier } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { CustomDialog_disclaimer } from '../uicomponent/Disclaimer'
import { HomePage, NoKeyInJSON } from "homepage"
import { Settings } from "settings"
import { WriteToJson, Logger, Preference, CatchSecretByScan, ISecretItem } from "utils"
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';
import { CustomDialog_editSecret } from "uicomponent"


const TAG: string = "Index"
const logger = new Logger(getContext(this))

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
  @Builder
  Title() {
    Row() {
      if (this.currentIndex === 0) {
        Text($r('app.string.Title')).fontSize(24).fontWeight(FontWeight.Bold)
      } else {
        Text($r("app.string.Title_Settings")).fontSize(24).fontWeight(FontWeight.Bold)
      }
    }
    .width("30%")
      .height("100%")
      .margin({ left: 18 })
      .justifyContent(FlexAlign.Start)
  }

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

  private addTOTPKeyByInput(): SheetInfo {
    return {
      title: '手动输入 TOTP 验证码参数',
      action: () => {
        this.newTOTPItem.open();
      }
    };
  }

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
          promptAction.showToast({
            message: `错误：${e.message} (${TAG})`,
            duration: 2000
          });
          logger.error(Constants.DOMAIN, TAG, "ADD button: %{public}s", String(e));
        }
      }
    };
  }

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

  onPageHide(): void {
    this.onForeground = false;
  }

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
