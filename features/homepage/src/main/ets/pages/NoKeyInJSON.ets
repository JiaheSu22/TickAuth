/*
  文件说明：
  空态页：当应用内尚无任何密钥数据时展示。提供“扫码添加/手动输入”两种新增方式，
  并通过弹窗组件完成别名与参数填写，最终写入 JSON 存储。
  使用组件：Row/Column、Image、Text、CustomDialog、SelectDialog、Preference/WriteToJson、ScanKit。
  生命周期：主要由弹窗的 onWillDismiss 与页面状态 isConfirm/CustomDialog_editTOTPItemIsClosed 协作控制流程。
*/

import { Constants } from "../common/Constants";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { Logger, WriteToJson, CatchSecretByScan } from "utils";
import { CustomDialog_editSecret } from "uicomponent"
import { common } from "@kit.AbilityKit";
import { promptAction, SelectDialog } from "@kit.ArkUI";

const TAG: string = "NoKeyInJSON"
const logger = new Logger(getContext(this))

// 空态页面：当无任何密钥时展示，引导用户扫码或手动新增
@Component
export struct NoKeyInJSON {
  @State alias: string = "";
  @State secret: string = "";
  @State digit: number = 6;
  @State timeStep: number = 30;
  @State algorithm: string = "SHA1";
  @State rawSecretParam: string = "";
  @Link hasKey: boolean;
  @State isConfirm: boolean = false;
  @State CustomDialog_editTOTPItemIsClosed: boolean = false;
  @Consume("pathStack") pathStack: NavPathStack;

  // 选择新增方式的列表（扫码 / 手动输入）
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
        {
          title: '扫码添加',
          action: async () => {
            try {
              hilog.info(Constants.DOMAIN, TAG, "The ADD button was clicked")
              CatchSecretByScan(this.context).then((value) => {
                this.rawSecretParam = value.raw
                const secretParam = value.SecretParams;
                this.secret = secretParam.secret;
                this.digit = secretParam.digits;
                this.algorithm = secretParam.algorithm;
                this.timeStep = secretParam.period;

                hilog.info(Constants.DOMAIN, TAG, "The SECRET accepted: %{private}s", String(this.alias))

                this.editTOTPItem.open()
                hilog.info(Constants.DOMAIN, TAG, "The editTOTPItem DIALOG opened")
              })

              // 等待用户输入
              while (!this.CustomDialog_editTOTPItemIsClosed) {
                await new Promise<void>(resolve => setTimeout(resolve, 100));
              }

              if (this.isConfirm) {
                hilog.debug(Constants.DOMAIN, TAG, "The edited alias is %{public}s", this.alias)

                await this.writeToJson.write({
                  type: "normal",
                  alias: this.alias,
                  secret: this.secret,
                  digit: this.digit,
                  timeStep: this.timeStep,
                  algorithm: this.algorithm,
                  raw: this.rawSecretParam
                });
                hilog.debug(Constants.DOMAIN, TAG, "WriteToJson completed", this.alias)

                this.hasKey = true;
                this.CustomDialog_editTOTPItemIsClosed = false
                logger.info(Constants.DOMAIN, TAG, "The SECRET(%{public}s) has been added", this.alias)
              }
            } catch (e) {
              promptAction.showToast({
                message: `错误：${e.message} (${TAG})`,
                duration: 2000
              });
              logger.error(Constants.DOMAIN, TAG, "ADD button: %{public}s", String(e));
            }
          }
        },
        {
          title: '手动输入 TOTP 验证码参数',
          action: () => {
            this.newTOTPItem.open()
          }
        },
        {
          title: '添加 Steam 手机令牌',
          action: () => {
            // try {
            //   this.pathStack.pushPath({ name: "SteamPage" })
            // } catch (e) {
            //   promptAction.showToast({
            //     message: `错误：${e.message} (${TAG})`,
            //     duration: 2000
            //   });
            //   logger.error(Constants.DOMAIN, TAG, "pushPath(SteamPage) Fatal: %{public}s code: {public}d", e.message, e.code)
            // }
            promptAction.showToast({
              message: "部分问题暂未修复，下个版本将修复支持",
              duration: 2000
            });
          }
        }
      ]
    })
  })

  // 手动新增 TOTP 的弹窗控制器：确认后在上层写入 JSON 并刷新首页
  newTOTPItem: CustomDialogController = new CustomDialogController({
    builder: CustomDialog_editSecret(
      {
        cancel: () => {
          this.hasKey = false;
        },

        confirm: async () => {
          this.hasKey = true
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

    onWillDismiss:(dismissDialogAction: DismissDialogAction)=> {
      hilog.debug(Constants.DOMAIN, TAG, "editTOTPItem: User try to exit. Action: %{public}s", dismissDialogAction.reason.toString())
    }
  });

  private context = getContext(this) as common.UIAbilityContext;
  private writeToJson = new WriteToJson(this.context.filesDir + Constants.SECRET_FILE_DIR)

  // 编辑别名弹窗：供扫码解析后填写别名并确认写入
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
  });

  // 构建：中央大图 + 引导文案；点击大图打开新增方式选择
  build() {
    Row() {
      Column() {
        Image($r('app.media.plus_square'))
          .size({ height: $r('app.float.NoKeyInJSON_Image_size'), width: $r('app.float.NoKeyInJSON_Image_size') })
          .margin({ bottom: Constants.NOKEYINJSON_IMAGE_MARGIN })
          .onClick(() => {
            this.dialogControllerList.open()
          })

        Text($r('app.string.NoKeyInJSON_content'))
          .fontSize($r('app.float.NoKeyInJSON_fontsize'))
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.NoKeyInJSON_fontcolor'))
      }
      .width(Constants.HOMEPAGE_SIZE)
    }
    .height(Constants.HOMEPAGE_SIZE)
  }
}
