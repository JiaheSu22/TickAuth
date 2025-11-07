import { StatisticsView } from "../view/StatisticsView"

@Component
export struct Statistics {
  @Link refresh: boolean;
  @Link onForeground: boolean;

  aboutToAppear(): void {
    // 每次进入统计页面时触发刷新
    // 通过修改refresh来触发StatisticsView的刷新
  }

  build() {
    Column() {
      StatisticsView({ refresh: this.refresh, onForeground: this.onForeground })
    }
    .width('100%')
      .height("100%")
      .padding({ top: 36 })
  }
}

