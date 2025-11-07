/*
  文件说明：
  JSON 存储工具，负责在应用私有目录（filesDir）读写密钥列表（secret.json）。
  提供写入/追加/编辑/删除/存在性判断等方法，所有操作均以数组为单位存储。
  使用组件：@kit.CoreFileKit（文件 IO）、ArkTS JSON、hilog 日志。
  生命周期：纯工具类，无 UI 生命周期。
*/

import { fileIo as fs } from '@kit.CoreFileKit';
import { JSON } from "@kit.ArkTS"
import { Logger } from './Logger';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "WriteToJson";
const logger = new Logger(getContext(this))

// 密钥条目数据结构：与存储文件 secret.json 的元素一一对应
export interface ISecretItem {
  type: string;
  alias: string;
  secret: string;
  digit: number;
  timeStep: number;
  algorithm: string;
  raw: string;
}

// JSON 存储工具：负责在应用私有目录中读写密钥列表
export class WriteToJson {
  private filePath: string;

  // 构造：传入完整文件路径（如 context.filesDir + "/secret.json"）
  constructor(filePath: string) {
    this.filePath = filePath;
  }

  // 读取 JSON 文件：返回密钥数组；不存在或为空时返回空数组
  private async readJsonFile(): Promise<ISecretItem[]> {
    let dataArray: ISecretItem[] = [];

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
      logger.warn(Constants.DOMAIN, TAG, "File not found or empty, creating a new one.");
    }

    return dataArray;
  }

  // 写入 JSON 文件：以 TRUNC 方式覆盖存储，确保一致性
  private async writeJsonFile(dataArray: ISecretItem[]): Promise<void> {
    const fd = (
      await fs.open(this.filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC)
    ).fd;
    await fs.write(fd, JSON.stringify(dataArray, null, 2));
    fs.close(fd)
  }

  // 写入/更新单个条目：按 alias 去重；存在则覆盖，不存在则追加
  async write(newItem: ISecretItem): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Write mode start");

    try {
      const dataArray = await this.readJsonFile();
      const index = dataArray.findIndex((item) => item.alias === newItem.alias);

      if (index !== -1) {
        dataArray[index] = newItem;
        hilog.warn(
          Constants.DOMAIN,
          TAG,
          "%{public}s(Alias) already exists and has overwritten the original data",
          newItem.alias
        );
      } else {
        dataArray.push(newItem);
        hilog.info(Constants.DOMAIN, TAG, "%{public}s(Alias) added successfully", newItem.alias);
      }

      await this.writeJsonFile(dataArray);
      hilog.info(Constants.DOMAIN, TAG, "Write mode succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Write mode fatal: %{public}s", String(e));
      throw new Error(`Write mode fatal: ${e}`);
    }
  }

  // 追加多个条目：入参为 JSON 数组字符串；按 alias 去重
  async append(jsonString: string): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Append mode start");

    try {
      const dataArray = await this.readJsonFile();
      const newContent = JSON.parse(jsonString);

      if (!Array.isArray(newContent)) {
        throw new Error("Provided string content must be a JSON array.");
      }

      newContent.forEach((newItem: ISecretItem) => {
        const index = dataArray.findIndex((item) => item.alias === newItem.alias);

        if (index !== -1) {
          dataArray[index] = newItem;
          hilog.warn(
            Constants.DOMAIN,
            TAG,
            "%{public}s(Alias) already exists and has overwritten the original data",
            newItem.alias
          );
        } else {
          dataArray.push(newItem);
          hilog.info(Constants.DOMAIN, TAG, "%{public}s(Alias) added successfully", newItem.alias);
        }
      });

      await this.writeJsonFile(dataArray);
      hilog.info(Constants.DOMAIN, TAG, "Append mode succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Append mode fatal: %{public}s", String(e));
      throw new Error(`Append mode fatal: ${e}`);
    }
  }

  // 编辑条目：要求 oldItem 与现存数据完全一致以避免误修改
  async edit(oldItem: ISecretItem, newItem: ISecretItem): Promise<void> {
    hilog.info(Constants.DOMAIN, TAG, "Edit mode start");

    try {
      const dataArray = await this.readJsonFile();
      const index = dataArray.findIndex((item) => item.alias === oldItem.alias);

      if (index !== -1) {
        if (JSON.stringify(dataArray[index]) === JSON.stringify(oldItem)) {
          dataArray[index] = newItem;
          hilog.info(
            Constants.DOMAIN,
            TAG,
            "%{public}s(Alias) successfully updated to %{public}s(Alias)",
            oldItem.alias,
            newItem.alias
          );
        } else {
          throw new Error("Old item does not match the existing data.");
        }
      } else {
        throw new Error(`Item with alias "${oldItem.alias}" not found.`);
      }

      await this.writeJsonFile(dataArray);
      hilog.info(Constants.DOMAIN, TAG, "Edit mode succeed");
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Edit mode fatal: %{public}s", String(e));
      throw new Error(`Edit mode fatal: ${e}`);
    }
  }

  // 删除条目：按 alias 过滤并重写文件；返回是否仍有剩余条目
  async remove(alias: string): Promise<boolean> {
    hilog.info(Constants.DOMAIN, TAG, "Remove mode start");

    try {
      const fileExists = await fs.access(this.filePath);

      if (fileExists) {
        const dataArray = await this.readJsonFile();
        const filteredArray = dataArray.filter((item) => item.alias !== alias);

        await this.writeJsonFile(filteredArray);
        hilog.info(
          Constants.DOMAIN,
          TAG,
          "%{public}s(Alias) removed successfully, remaining items: %{public}d",
          alias,
          filteredArray.length
        );

        return filteredArray.length > 0;
      } else {
        hilog.info(Constants.DOMAIN, TAG, "Remove: File does not exist.");
        return false;
      }
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "Remove mode fatal: %{public}s", String(e));
      return false;
    }
  }

  // 是否存在至少一个条目：用于首页决定展示空态或列表
  async hasSecret(): Promise<boolean> {
    hilog.info(Constants.DOMAIN, TAG, "HasSecret mode start");

    try {
      const fileExists = await fs.access(this.filePath);

      if (fileExists) {
        const dataArray = await this.readJsonFile();
        const hasData = dataArray.length > 0;
        hilog.info(
          Constants.DOMAIN,
          TAG,
          "HasSecret: File exists and contains %{public}d item(s).",
          dataArray.length
        );
        return hasData;
      } else {
        hilog.info(Constants.DOMAIN, TAG, "HasSecret: File does not exist.");
        return false;
      }
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "HasSecret mode fatal: %{public}s", String(e));
      return false;
    }
  }

  // 是否存在匹配的条目：可按别名与类型任意组合查询
  async isExist(alias?: string, type?: string): Promise<boolean> {
    if (!alias && !type) {
      throw new Error("At least one of 'alias' or 'type' must be provided.");
    }

    hilog.info(Constants.DOMAIN, TAG, "isExist mode start");

    try {
      const fileExists = await fs.access(this.filePath);

      if (fileExists) {
        const dataArray = await this.readJsonFile();

        const exists = dataArray.some((item) => {
          const aliasMatch = alias ? item.alias === alias : true;
          const typeMatch = type ? item.type === type : true;
          return aliasMatch && typeMatch;
        });

        hilog.info(
          Constants.DOMAIN,
          TAG,
          "isExist: Matching item with alias '%{public}s' and type '%{public}s' is %{public}s",
          alias || "(any)",
          type || "(any)",
          exists ? "found" : "not found"
        );

        return exists;
      } else {
        hilog.info(Constants.DOMAIN, TAG, "isExist: File does not exist.");
        return false;
      }
    } catch (e) {
      logger.fatal(Constants.DOMAIN, TAG, "isExist mode fatal: %{public}s", String(e));
      throw new Error(`isExist mode fatal: ${e}`);
    }
  }

}

