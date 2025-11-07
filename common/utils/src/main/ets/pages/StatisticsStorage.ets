/*
  文件说明：
  统计数据存储工具，负责在应用私有目录（filesDir）读写统计信息（statistics.json）。
  记录每个验证码的复制次数和时间戳，提供统计查询和导出功能。
  使用组件：@kit.CoreFileKit（文件 IO）、ArkTS JSON、hilog 日志。
  生命周期：纯工具类，无 UI 生命周期。
*/

import { fileIo as fs } from '@kit.CoreFileKit';
import { JSON } from "@kit.ArkTS"
import { Logger } from './Logger';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "StatisticsStorage";
const logger = new Logger(getContext(this))

// 统计数据条目：记录单个验证码的复制统计
export interface ICopyStat {
  alias: string;           // 验证码别名
  count: number;           // 复制次数
  lastCopyTime: number;    // 最后复制时间戳
  copyHistory: number[];   // 复制时间戳历史（可选，用于详细分析）
}

// 统计数据存储工具：负责在应用私有目录中读写统计信息
export class StatisticsStorage {
  private filePath: string;

  // 构造：传入完整文件路径（如 context.filesDir + "/statistics.json"）
  constructor(filePath: string) {
    this.filePath = filePath;
  }

  // 读取 JSON 文件：返回统计数组；不存在或为空时返回空数组
  private async readJsonFile(): Promise<ICopyStat[]> {
    let dataArray: ICopyStat[] = [];

    try {
      const res: boolean = await fs.access(this.filePath);
      if (res) {
        const fileContent = await fs.readText(this.filePath);
        if (fileContent.trim().length !== 0) {
          const data = JSON.parse(fileContent);
          dataArray = Array.isArray(data) ? data : [data];
        }
      }
    } catch (e) {
      logger.warn(Constants.DOMAIN, TAG, "Statistics file not found or empty, creating a new one.");
    }

    return dataArray;
  }

  // 写入 JSON 文件：以 TRUNC 方式覆盖存储，确保一致性
  private async writeJsonFile(dataArray: ICopyStat[]): Promise<void> {
    const fd = (
      await fs.open(this.filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC)
    ).fd;
    await fs.write(fd, JSON.stringify(dataArray, null, 2));
    fs.close(fd)
  }

  // 记录一次复制事件：如果alias已存在则增加计数，否则创建新记录
  async recordCopy(alias: string): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Record copy for alias: %{public}s", alias);

    try {
      const dataArray = await this.readJsonFile();
      const timestamp = Date.now();
      const index = dataArray.findIndex((item) => item.alias === alias);

      if (index !== -1) {
        // 已存在，增加计数
        dataArray[index].count += 1;
        dataArray[index].lastCopyTime = timestamp;
        // 保留最近100条历史记录
        if (dataArray[index].copyHistory) {
          dataArray[index].copyHistory.push(timestamp);
          if (dataArray[index].copyHistory.length > 100) {
            dataArray[index].copyHistory = dataArray[index].copyHistory.slice(-100);
          }
        } else {
          dataArray[index].copyHistory = [timestamp];
        }
        hilog.info(Constants.DOMAIN, TAG, "Copy count updated for %{public}s: %{public}d", alias, dataArray[index].count);
      } else {
        // 不存在，创建新记录
        dataArray.push({
          alias: alias,
          count: 1,
          lastCopyTime: timestamp,
          copyHistory: [timestamp]
        });
        hilog.info(Constants.DOMAIN, TAG, "New copy record created for %{public}s", alias);
      }

      await this.writeJsonFile(dataArray);
      hilog.info(Constants.DOMAIN, TAG, "Record copy succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Record copy fatal: %{public}s", String(e));
      throw new Error(`Record copy fatal: ${e}`);
    }
  }

  // 获取所有统计数据：按复制次数降序排序
  async getAllStats(): Promise<ICopyStat[]> {
    hilog.info(Constants.DOMAIN, TAG, "Get all stats");

    try {
      const dataArray = await this.readJsonFile();
      // 按复制次数降序排序
      dataArray.sort((a, b) => b.count - a.count);
      return dataArray;
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Get all stats fatal: %{public}s", String(e));
      return [];
    }
  }

  // 获取指定alias的统计数据
  async getStatByAlias(alias: string): Promise<ICopyStat | null> {
    hilog.info(Constants.DOMAIN, TAG, "Get stat for alias: %{public}s", alias);

    try {
      const dataArray = await this.readJsonFile();
      const stat = dataArray.find((item) => item.alias === alias);
      return stat || null;
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Get stat by alias fatal: %{public}s", String(e));
      return null;
    }
  }

  // 获取总复制次数
  async getTotalCopyCount(): Promise<number> {
    try {
      const dataArray = await this.readJsonFile();
      return dataArray.reduce((sum, item) => sum + item.count, 0);
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Get total copy count fatal: %{public}s", String(e));
      return 0;
    }
  }

  // 清空所有统计数据
  async clearAll(): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Clear all statistics");

    try {
      await this.writeJsonFile([]);
      hilog.info(Constants.DOMAIN, TAG, "Clear all statistics succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Clear all statistics fatal: %{public}s", String(e));
      throw new Error(`Clear all statistics fatal: ${e}`);
    }
  }

  // 删除指定alias的统计数据
  async removeStat(alias: string): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Remove stat for alias: %{public}s", alias);

    try {
      const dataArray = await this.readJsonFile();
      const filteredArray = dataArray.filter((item) => item.alias !== alias);
      await this.writeJsonFile(filteredArray);
      hilog.info(Constants.DOMAIN, TAG, "Remove stat succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Remove stat fatal: %{public}s", String(e));
      throw new Error(`Remove stat fatal: ${e}`);
    }
  }
}

