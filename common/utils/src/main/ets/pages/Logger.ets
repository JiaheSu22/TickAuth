/*
  文件说明：
  双通道日志工具。既调用系统 hilog 输出到控制台，也将格式化后的日志
  追加写入应用私有目录下的日志文件，便于问题追踪与用户反馈。
  使用组件：@ohos.file.fs（文件 IO）、hilog。
  生命周期：纯工具类，无 UI 生命周期。
*/

import fs from "@ohos.file.fs";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { Constants } from "../common/Constants";

// 双通道日志器：
// - 调用 hilog 输出到系统
// - 同时追加写入应用 filesDir 下日志文件，便于问题追踪
export class Logger {
  private filePath: string;

  // 构造：根据上下文拼接日志文件路径
  constructor(context: Context) {
    this.filePath = context.filesDir + Constants.LOG_FILE_DIR;
  }

  // 追加写日志到文件：一行一条
  private async writeToFile(message: string): Promise<void> {
    const fd = (await fs.open(this.filePath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.APPEND)).fd;
    await fs.write(fd, message + "\n");
    fs.close(fd);
  }

  // 格式化日志：注入时间戳/级别/域/标签，展开 %{public}/%{private} 参数
  private formatMessage(
    level: string,
    domain: number,
    tag: string,
    format: string,
    args: (string | number | boolean)[]
  ): string {
    let argIndex = 0;
    const formattedMessage = format.replace(/%\{(public|private)\}[sd]/g, () => {
      const arg = args[argIndex++];
      return String(arg);
    });
    const timestamp = new Date().toISOString();
    return `[${timestamp}] [${level}] [Domain: ${domain}] [${tag}] ${formattedMessage}`;
  }

  // 底层汇聚：调用 hilog 并写文件
  private log(
    level: string,
    hilogMethod: Function,
    domain: number,
    tag: string,
    format: string,
    args: (string | number | boolean)[]
  ): void {
    hilogMethod(domain, tag, format, ...args);
    const message = this.formatMessage(level, domain, tag, format, args);
    this.writeToFile(message);
  }

  debug(domain: number, tag: string, format: string, ...args: (string | number | boolean)[]): void {
    this.log("DEBUG", hilog.debug, domain, tag, format, args);
  }

  info(domain: number, tag: string, format: string, ...args: (string | number | boolean)[]): void {
    this.log("INFO", hilog.info, domain, tag, format, args);
  }

  warn(domain: number, tag: string, format: string, ...args: (string | number | boolean)[]): void {
    this.log("WARN", hilog.warn, domain, tag, format, args);
  }

  error(domain: number, tag: string, format: string, ...args: (string | number | boolean)[]): void {
    this.log("ERROR", hilog.error, domain, tag, format, args);
  }

  fatal(domain: number, tag: string, format: string, ...args: (string | number | boolean)[]): void {
    this.log("FATAL", hilog.fatal, domain, tag, format, args);
  }
}