/*
  文件说明：
  偏好存储封装。对 ArkData Preferences 进行简化封装，提供 has/get/put 常用接口，
  用于保存轻量级配置（如排序开关、免责声明确认等）。
  使用组件：@kit.ArkData（preferences）。
  生命周期：纯工具类，无 UI 生命周期。
*/

import { preferences } from "@kit.ArkData"

// 偏好存储封装：基于 ArkData Preferences 的简化读写接口
export class Preference {
  context: Context;
  fileName: string;
  preferences: Promise<preferences.Preferences>;

  // 构造：文件名对应到同一应用下的 KV 实例
  constructor(context: Context, fileName: string) {
    this.context = context;
    this.fileName = fileName;
    this.preferences = preferences.getPreferences(this.context, this.fileName);
  }

  // 是否存在指定键
  public async has(name: string) {
    return (await this.preferences).hasSync(name);
  }

  // 读取：如未设置则返回默认值
  public async get(name: string, defValue: preferences.ValueType): Promise<string | number | bigint | boolean | Object> {
    return (await this.preferences).getSync(name, defValue)
  }

  // 写入：同步写 KV 后 flush 持久化
  public async put(name: string, value: preferences.ValueType) {
    const preferences = await this.preferences;

    preferences.putSync(name, value);
    preferences.flush();
  }
}