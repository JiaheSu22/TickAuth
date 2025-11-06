import { preferences } from "@kit.ArkData"

export class Preference {
  context: Context;
  fileName: string;
  preferences: Promise<preferences.Preferences>;

  constructor(context: Context, fileName: string) {
    this.context = context;
    this.fileName = fileName;
    this.preferences = preferences.getPreferences(this.context, this.fileName);
  }

  public async has(name: string) {
    return (await this.preferences).hasSync(name);
  }

  public async get(name: string, defValue: preferences.ValueType): Promise<string | number | bigint | boolean | Object> {
    return (await this.preferences).getSync(name, defValue)
  }

  public async put(name: string, value: preferences.ValueType) {
    const preferences = await this.preferences;

    preferences.putSync(name, value);
    preferences.flush();
  }
}