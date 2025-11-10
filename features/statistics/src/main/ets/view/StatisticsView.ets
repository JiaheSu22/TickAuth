/*
  文件说明：
  统计页面主视图。展示验证码复制统计信息，包括柱状图、饼图等可视化图表。
  使用组件：List/ForEach、StatisticsStorage、Canvas（图表绘制）。
  生命周期：aboutToAppear 时加载统计数据；支持导出功能。
*/

import { StatisticsStorage, ICopyStat, Logger, JumpToApp, WriteToJson, ISecretItem } from "utils";
import { Constants } from "../common/Constants";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { promptAction } from "@kit.ArkUI";
import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ChartCanvas } from '../components/ChartCanvas';

const TAG: string = "StatisticsView";
const logger = new Logger(getContext(this))

@Component
export struct StatisticsView {
  @Link refresh: boolean;
  @Link onForeground: boolean;
  @State statisticsList: Array<ICopyStat> = [];
  @State totalCopyCount: number = 0;
  @State totalAccountCount: number = 0; // 所有账户数量
  @State maxCount: number = 0; // 用于图表缩放

  private context = getContext(this) as common.UIAbilityContext;
  private statisticsStorage = new StatisticsStorage(this.context.filesDir + "/statistics.json");
  private writeToJson = new WriteToJson(this.context.filesDir + "/secret.json");
  private jumpToApp = new JumpToApp(this.context);

  // 监听刷新和前台状态变化
  async aboutToUpdate(): Promise<void> {
    if (this.refresh || this.onForeground) {
      await this.loadStatistics();
    }
  }

  // 加载统计数据
  async loadStatistics() {
    hilog.info(Constants.DOMAIN, TAG, "Load statistics start");
    try {
      // 加载复制统计
      this.statisticsList = await this.statisticsStorage.getAllStats();
      this.totalCopyCount = await this.statisticsStorage.getTotalCopyCount();
      this.maxCount = this.statisticsList.length > 0 ? this.statisticsList[0].count : 1;
      
      // 加载所有账户数量
      await this.loadTotalAccountCount();
      
      hilog.info(Constants.DOMAIN, TAG, "Load statistics succeed, total copies: %{public}d, total accounts: %{public}d", 
        this.totalCopyCount, this.totalAccountCount);
    } catch (e) {
      logger.error(Constants.DOMAIN, TAG, "Load statistics error: %{public}s", String(e));
    }
  }

  // 加载所有账户数量
  async loadTotalAccountCount() {
    try {
      const filePath = this.context.filesDir + "/secret.json";
      const fileExists = await fs.access(filePath);
      if (fileExists) {
        const file = await fs.open(filePath, fs.OpenMode.READ_ONLY);
        const content = await fs.readText(file.path);
        fs.close(file.fd);
        
        if (content.trim().length > 0) {
          const data: ISecretItem[] = JSON.parse(content.replace(/[\u0000-\u001F\u007F-\u009F]/g, "").trim());
          this.totalAccountCount = Array.isArray(data) ? data.length : (data ? 1 : 0);
        } else {
          this.totalAccountCount = 0;
        }
      } else {
        this.totalAccountCount = 0;
      }
    } catch (e) {
      logger.error(Constants.DOMAIN, TAG, "Load total account count error: %{public}s", String(e));
      this.totalAccountCount = 0;
    }
  }

  // 导出统计数据
  async exportStatistics() {
    try {
      const documentSaveOptions = new picker.DocumentSaveOptions();
      documentSaveOptions.newFileNames = ["statistics.json"];
      documentSaveOptions.fileSuffixChoices = ['.json'];

      const documentViewPicker = new picker.DocumentViewPicker(this.context);
      documentViewPicker.save(documentSaveOptions).then((documentSaveResult: Array<string>) => {
        fs.open(documentSaveResult[0], fs.OpenMode.READ_WRITE).then((file) => {
          interface ExportData {
            exportTime: string;
            totalCopyCount: number;
            statistics: Array<ICopyStat>;
          }
          const exportData: ExportData = {
            exportTime: new Date().toISOString(),
            totalCopyCount: this.totalCopyCount,
            statistics: this.statisticsList
          };
          fs.write(file.fd, JSON.stringify(exportData, null, 2)).then(() => {
            fs.close(file.fd);
            this.jumpToApp.app("com.huawei.hmos.files", "EntryAbility");
            promptAction.showToast({
              message: "统计数据已导出",
              duration: 2000
            });
            hilog.debug(Constants.DOMAIN, TAG, "Export statistics succeed");
          }).catch((e: BusinessError) => {
            promptAction.showToast({
              message: `导出失败：${e.message}`,
              duration: 2000
            });
            fs.close(file.fd);
            logger.error(Constants.DOMAIN, TAG, "Export statistics fatal: %{public}s", String(e));
          });
        });
      }).catch((e: BusinessError) => {
        promptAction.showToast({
          message: `导出失败：${e.message}`,
          duration: 2000
        });
        logger.error(Constants.DOMAIN, TAG, "Export statistics fatal: %{public}s", String(e));
      });
    } catch (e) {
      promptAction.showToast({
        message: `导出失败：${String(e)}`,
        duration: 2000
      });
      logger.error(Constants.DOMAIN, TAG, "Export statistics fatal: %{public}s", String(e));
    }
  }

  build() {
    Scroll() {
      Column() {
        // 统计概览卡片
        this.buildOverviewCard()

        // 图表展示区域
        if (this.statisticsList.length > 0) {
          this.buildBarChart()
        } else {
          this.buildEmptyState()
        }

        // 数据列表
        if (this.statisticsList.length > 0) {
          this.buildStatisticsList()
        }

        // 导出按钮
        this.buildExportButton()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 16 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Auto)
    .backgroundColor(Color.White)
    .onAppear(() => {
      // 组件显示时刷新数据（双重保险）
      this.loadStatistics();
    })
  }

  @Builder
  buildOverviewCard() {
    Column() {
      Text("统计概览")
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 12 })

      Row() {
        Column() {
          Text(this.totalCopyCount.toString())
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_primary'))
          Text("总复制次数")
            .fontSize(14)
            .fontColor(Color.Gray)
            .margin({ top: 4 })
        }
        .width('50%')
        .alignItems(HorizontalAlign.Center)

        Column() {
          Text(this.totalAccountCount.toString())
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_primary'))
          Text("验证码数量")
            .fontSize(14)
            .fontColor(Color.Gray)
            .margin({ top: 4 })
        }
        .width('50%')
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .margin({ top: 12, bottom: 12 })
    .borderRadius(12)
    .backgroundColor(Color.White)
  }

  @Builder
  buildBarChart() {
    Column() {
      Text("复制次数统计")
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 16 })

      // 使用Column和Row构建柱状图
      Column() {
        ForEach(this.statisticsList.slice(0, 10), (item: ICopyStat) => {
          Row() {
            // 标题列
            Column() {
              Text(item.alias)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .maxLines(1)
            }
            .width('30%')
            .alignItems(HorizontalAlign.Start)
            .justifyContent(FlexAlign.Center)

            // 柱状图列
            Column() {
              Stack({ alignContent: Alignment.End }) {
                // 背景条
                Row()
                  .width('100%')
                  .height(32)
                  .backgroundColor('#F5F5F5')
                  .borderRadius(16)

                // 数据条
                Row()
                  .width(`${(item.count / this.maxCount) * 100}%`)
                  .height(32)
                  .backgroundColor("#93B5CF")
                  .borderRadius(16)
                  .animation({
                    duration: 500,
                    curve: Curve.EaseOut
                  })

                // 数值标签
                Text(item.count.toString())
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .margin({ right: 12 })
              }
              .width('100%')
              .height(32)
            }
            .width('70%')
          }
          .width('100%')
          .height(48)
          .margin({ bottom: 8 })
        }, (item: ICopyStat) => item.alias)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .margin({ bottom: 12 })
    .borderRadius(12)
    .backgroundColor(Color.White)
  }

  @State progressAnimation: number = 0;
  @State currentProgressItem: ICopyStat | null = null;
  @State private animationTimer: number = -1;

  aboutToAppear(): void {
    // 加载统计数据
    this.loadStatistics();
    
    // 如果有数据，启动动画
    if (this.statisticsList.length > 0) {
      this.currentProgressItem = this.statisticsList[0];
      this.startProgressAnimation();
    }
  }

  private startProgressAnimation(): void {
    const ANIMATION_DURATION = 3000; // 3秒一个循环
    const ANIMATION_STEP = 16; // 约60fps
    const startTime = Date.now();

    // 清除可能存在的旧定时器
    if (this.animationTimer !== -1) {
      clearTimeout(this.animationTimer);
    }

    const updateProgress = () => {
      const currentTime = Date.now();
      const elapsed = currentTime - startTime;
      
      if (elapsed < ANIMATION_DURATION) {
        this.progressAnimation = (elapsed / ANIMATION_DURATION) * 100;
        this.animationTimer = setTimeout(updateProgress, ANIMATION_STEP);
      } else {
        // 一个循环结束，切换到下一个项目
        const currentIndex = this.statisticsList.findIndex(item => item === this.currentProgressItem);
        const nextIndex = (currentIndex + 1) % Math.min(this.statisticsList.length, 10);
        this.currentProgressItem = this.statisticsList[nextIndex];
        this.progressAnimation = 0;
        this.animationTimer = setTimeout(() => this.startProgressAnimation(), 100);
      }
    };

    updateProgress();
  }

  @Builder
  buildEmptyState() {
    Column() {
      Text("暂无统计数据")
        .fontSize(16)
        .fontColor(Color.Gray)
        .margin({ top: 40, bottom: 40 })
    }
    .width('100%')
    .borderRadius(12)
    .backgroundColor(Color.White)
  }

  @Builder
  buildStatisticsList() {
    Column() {
      Text("详细数据")
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 12 })

      Column() {
        ForEach(this.statisticsList, (item: ICopyStat) => {
          Row() {
            Column() {
              Text(item.alias)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .maxLines(1)

              Text(`复制 ${item.count} 次`)
                .fontSize(12)
                .fontColor(Color.Gray)
                .margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Start)
            .flexGrow(1)

            Text(item.count.toString())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor("#93B5CF")
          }
          .width('100%')
          .padding(12)
          .margin({ bottom: 8 })
          .borderRadius(8)
          .backgroundColor(Color.White)
        }, (item: ICopyStat) => item.alias)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .margin({ bottom: 12 })
    .borderRadius(12)
    .backgroundColor(Color.White)
  }

  @Builder
  buildExportButton() {
    Button("导出统计数据")
      .width('100%')
      .height(48)
      .backgroundColor("#93B5CF")
      .fontColor(Color.White)
      .fontSize(16)
      .onClick(() => {
        this.exportStatistics();
      })
      .margin({ top: 12 })
  }
}

