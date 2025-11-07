/*
  文件说明：
  设置页主视图。启动时从 rawfile/settings.json 读取设置项，渲染为列表。
  支持“按字母排序”开关（偏好持久化）与“导入和导出/关于”等跳转项。
  使用组件：List/ForEach、Preference、Navigation 路由（pushPath）。
  生命周期：aboutToAppear 时加载配置；交互通过 onClick/onChange 控制。
*/

import { bufferToString, Logger, Preference } from "utils";
import { Constants } from "../common/Constants";
import { SettingsItemClass } from "../model/SettingsItemModel"
import { hilog } from "@kit.PerformanceAnalysisKit";
import { promptAction } from "@kit.ArkUI";

const TAG: string = "SettingsItemView";
const logger = new Logger(getContext(this))

// 设置页主视图：从 rawfile/settings.json 加载设置项并渲染列表
@Component
export struct SettingsItemView {
  @Consume("pathStack") pathStack: NavPathStack;
  @State SettingsItemList: Array<SettingsItemClass> = [];

  aboutToAppear(): void {
    try {
      this.GetSettingsItemFromJson();
    } catch (e) {
      logger.error(Constants.DOMAIN, TAG, "GetSettingsItemFromJson fatal: %{public}s", String(e))
    }
  }

  // 读取原始配置文件 settings.json，并反序列化为 SettingsItem 列表
  async GetSettingsItemFromJson() {
    hilog.info(Constants.DOMAIN, TAG, "GetSettingsItemFromJson Start")

    getContext(this).resourceManager.getRawFileContent("settings.json").then((content) => {
      this.SettingsItemList = JSON.parse(bufferToString(content)) as SettingsItemClass[];
    })
  }

  // 构建设置列表：点击“导入和导出/关于”进行页面跳转
  build() {
    Column() {
      List({ space: Constants.SETTINGSITEM_LIST_SPACE }) {
        ForEach(this.SettingsItemList, (item: SettingsItemClass) => {
          ListItem() {
            SettingsItem({ settingsItem: item })
              .onClick(() => {
                if (item.title === "导入和导出") {
                  try {
                    this.pathStack.pushPath({ name: "ImportAndExport" })
                  } catch (e) {
                    promptAction.showToast({
                      message: `错误：${e.message} (${TAG})`,
                      duration: 2000
                    });
                    logger.error(Constants.DOMAIN, TAG, "pushPath(ImportAndExport) Fatal: %{public}s code: {public}d", e.message, e.code)
                  }
                }

                if (item.title === "关于") {
                  try {
                    this.pathStack.pushPath({ name: "About" })
                  } catch (e) {
                    promptAction.showToast({
                      message: `错误：${e.message} (${TAG})`,
                      duration: 2000
                    });
                    logger.error(Constants.DOMAIN, TAG, "pushPath Fatal: %{public}s code: {public}d", e.message, e.code)
                  }
                }
              })
          }
        }, (item: SettingsItemClass) => item.title)
      }
      .width(Constants.SETTINGSITEM_LIST_SIZE)
      .height(Constants.SETTINGSITEM_LIST_SIZE)
      .scrollBar(BarState.Auto)
      .padding({ left: $r('app.float.SettingsItemView_List_padding'), right: $r('app.float.SettingsItemView_List_padding') })
    }
    .margin({ top: $r('app.float.SettingsItemView_List_margin') })
  }
}

// 单个设置项组件：根据 title 决定是开关还是跳转项
@Component
struct SettingsItem {
  @Prop settingsItem: SettingsItemClass;
  @State isOn: boolean = false;
  @State isClick: boolean = false;

  private preferences = new Preference(getContext(this), "Preferences")

  // 生命周期：渲染前读取偏好，初始化开关状态
  aboutToAppear(): void {
    if (this.settingsItem.title === "按字母排序") {
      this.preferences.get(this.settingsItem.title, true).then((value) => {
        this.isOn = Boolean(value)
      })
    } else {
      this.preferences.get(this.settingsItem.title, false).then((value) => {
        this.isOn = Boolean(value)
      })
    }
  }

  // 构建：左侧图标 + 标题/内容 + 右侧为开关或跳转箭头
  build() {
    Row() {
      SymbolGlyph($r(this.settingsItem.symbol))
        .fontSize($r('app.float.SettingsItemView_ListItem_Symbol_size'))
        .alignSelf(ItemAlign.Center)

      Column() {
        Text(this.settingsItem.title)
          .height(Constants.SETTINGSITEMVIEW_LISTITEM_TITLE_HEIGHT)
          .width(Constants.SETTINGSITEMVIEW_LISTITEM_TITLE_WIDTH)
          .fontSize($r('app.float.SettingsItemView_ListItem_Title_fontsize'))
          .textAlign(TextAlign.Start)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .maxLines(Constants.SETTINGSITEMVIEW_LISTITEM_MAXLINE)
          .padding({ top: $r('app.float.SettingsItemView_ListItem_Title_margin') })

        Blank()

        Text(this.settingsItem.content)
          .height(Constants.SETTINGSITEMVIEW_LISTITEM_CONTENT_HEIGHT)
          .width(Constants.SETTINGSITEMVIEW_LISTITEM_CONTENT_WIDTH)
          .fontSize($r('app.float.SettingsItemView_ListItem_Content_fontsize'))
          .fontColor(Color.Gray)
          .textAlign(TextAlign.Start)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .maxLines(Constants.SETTINGSITEMVIEW_LISTITEM_MAXLINE)
          .padding({ bottom: $r('app.float.SettingsItemView_ListItem_Content_margin') })
      }
      .height(Constants.SETTINGSITEMVIEW_LISTITEM_TEXT_HEIGHT)
      .alignItems(HorizontalAlign.Center)
      .margin({ left: $r('app.float.SettingsItemView_ListItem_Text_left_margin'),
        top: $r('app.float.SettingsItemView_ListItem_Text_top_margin') })

      if (this.settingsItem.title !== "身份认证" && this.settingsItem.title !== "按字母排序") {
        if (this.settingsItem.title === "导入和导出" || this.settingsItem.title === "关于") {
          this.SwitchPage()
        }
      } else {
        this.Toggle()
      }
    }
    .width(Constants.SETTINGSITEMVIEW_LISTITEM_WIDTH)
    .height(Constants.SETTINGSITEMVIEW_LISTITEM_HEIGHT)
    .borderRadius($r('app.float.BorderRadius'))
    .backgroundColor(Color.White)
    .padding($r('app.float.SettingsItemView_ListItem_padding'))
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  // 开关组件：
  // - 写入 Preferences，实现持久化
  // - 变更时提示需要重启以生效（与首页排序逻辑解耦）
  Toggle() {
    Toggle({ type: ToggleType.Switch, isOn: this.isOn })
      .onClick(() => {
        this.isClick = true
      })
      .onChange((isOn: boolean) => {
        if (isOn) {
          this.preferences.put(this.settingsItem.title, true);
          if (this.isClick) {
            promptAction.showToast({
              message: "请重启应用以开启该功能",
              duration: 2500
            });
          }
        } else {
          this.preferences.put(this.settingsItem.title, false);
          if (this.isClick) {
            promptAction.showToast({
              message: "请重启应用以关闭该功能",
              duration: 2500
            });
          }
        }
      })
      .size({
        "width": $r('app.float.SettingsItemView_ListItem_Toggle_width'),
        "height": $r('app.float.SettingsItemView_ListItem_Toggle_height')
      })
      .selectedColor($r('app.color.toggleBackground'))
      .margin({ right: $r('app.float.SettingsItemView_ListItem_Toggle_margin') })
      .alignSelf(ItemAlign.Center)
  }

  @Builder
  // 跳转箭头（只读项），用于“导入和导出 / 关于”
  SwitchPage() {
    Blank()

    SymbolGlyph($r('sys.symbol.chevron_right'))
      .fontSize(30)
      .fontWeight(FontWeight.Normal)
      .fontColor([Color.Gray])
      .margin({ right: 14 })
      .alignSelf(ItemAlign.Center)
  }
}