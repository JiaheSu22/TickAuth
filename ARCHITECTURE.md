# TickAuth 项目架构说明（精简版）

本说明聚焦开发者编写的源代码，忽略 IDE/构建过程中生成的文件与产物。

## 目录总览（树状图 + 备注）

```text
/ (项目根)
├─ AppScope/
│  ├─ app.json5                  # 应用级元数据（包名、版本、图标、标签）
│  └─ resources/                 # 全局应用资源（多语言字符串、应用图标）
│
├─ common/                       # 公共库（可复用）
│  ├─ totp/                      # TOTP/HMAC 计算与页面
│  │  └─ src/main/ets/
│  │     ├─ common/Constants.ets # TOTP 模块常量
│  │     └─ pages/
│  │        ├─ GenerateTOTP.ets  # 生成 TOTP 的核心逻辑（导出方法）
│  │        └─ GenerateHMAC.ets  # HMAC 计算封装（SHA1/256 等）
│  │
│  ├─ uicomponent/               # 通用 UI 组件（对话框、提示等）
│  │  └─ src/main/ets/
│  │     ├─ common/Constants.ets # UI 组件样式/尺寸等常量
│  │     └─ pages/
│  │        ├─ EditSecret.ets    # 新增/编辑密钥的通用弹窗
│  │        └─ Warning.ets       # 通用警告弹窗
│  │
│  └─ utils/                     # 工具库（业务无关通用能力）
│     └─ src/main/ets/
│        ├─ pages/
│        │  ├─ Base32.ets        # Base32 解码
│        │  ├─ BufferUtil.ets    # Buffer 与字节工具
│        │  ├─ CatchSecretByScan.ets # 调用扫码能力解析 otpauth URI
│        │  ├─ JumpToApp.ets     # 跳转第三方 App 能力
│        │  ├─ Logger.ets        # 统一日志封装
│        │  ├─ Preference.ets    # 偏好存储封装（KV）
│        │  ├─ ProcessSecret.ets # 解析 otpauth 参数、格式化
│        │  └─ WriteToJSON.ets   # 将密钥列表读写到 filesDir/secret.json
│        └─ common/Constants.ets # 工具库常量
│
├─ features/                     # 业务功能模块
│  ├─ homepage/                  # 首页（展示 TOTP 列表）
│  │  └─ src/main/ets/
│  │     ├─ common/Constants.ets # 首页常量
│  │     ├─ model/TOTPModel.ets  # TOTP 列表模型、类型
│  │     └─ pages/
│  │        ├─ HomePage.ets      # 主页：展示与刷新验证码
│  │        └─ NoKeyInJSON.ets   # 空态页：无密钥时的占位与引导
│  │
│  └─ settings/                  # 设置页（排序、导入导出、关于）
│     └─ src/main/ets/
│        ├─ common/Constants.ets # 设置页常量
│        ├─ model/SettingsItemModel.ets # 设置项数据模型
│        ├─ pages/Settings.ets    # 设置页面容器
│        └─ view/
│           ├─ SettingsItemView.ets # 列表渲染、项点击跳转
│           ├─ ImportAndExport.ets  # 密钥导入导出
│           └─ About.ets            # 关于与反馈
│
├─ products/phone/               # 入口模块（手机端 Entry）
│  └─ src/main/ets/
│     ├─ common/Constants.ets    # App 级常量（标题、尺寸、路径等）
│     ├─ entryability/EntryAbility.ets  # 入口能力
│     ├─ entrybackupability/EntryBackupAbility.ets # 备份扩展能力
│     ├─ pages/Index.ets         # 应用主界面（Navigation + Tabs）
│     └─ uicomponent/Disclaimer.ets # 启动免责声明对话框
│
├─ build-profile.json5           # 工程构建总配置（模块列表等）
├─ oh-package.json5              # 根依赖声明
├─ products/phone/src/main/module.json5 # Entry 模块声明（权限、abilities、pages）
└─ README.md                     # 使用说明
```

## 模块职责与组件分布（详细说明）

### 1) Entry 应用层（`products/phone`）
- `pages/Index.ets`（核心容器）
  - 使用 `Navigation + Tabs` 作为应用根容器，满足 ArkTS 单根容器的编译要求。
  - 顶部标题栏：`Title()` 根据当前 Tab 显示“首页/设置”。
  - 右侧操作区：在首页 Tab 显示“+”按钮，触发新增密钥流程。
  - Tabs：
    - Tab 0：主页 Home（`features/homepage`）
      - 若有密钥则渲染 `HomePage`，无密钥则渲染 `NoKeyInJSON` 空态页。
    - Tab 1：设置 Settings（`features/settings`）
  - 业务状态：
    - 通过 `Preference` 读取“免责声明确认”与是否已有密钥的状态，控制 UI 展示。
  - 新增密钥流程：
    - 通过 `CatchSecretByScan` 扫码或手动输入，打开 `EditSecret` 弹窗，最终由 `WriteToJson` 写入 `secret.json`。
- `uicomponent/Disclaimer.ets`
  - 自定义对话框，展示使用与隐私声明，首次进入时通过 `Preference` 控制是否弹出。
- `entryability/EntryAbility.ets` 与 `entrybackupability/EntryBackupAbility.ets`
  - 入口与备份扩展能力的壳；主业务在 `Index.ets`。

### 2) 首页模块（`features/homepage`）
- `pages/HomePage.ets`
  - 展示与刷新 TOTP 列表，负责与 `GenerateTOTP`、`GetTOTPTimeInfo` 协同更新 UI。
- `pages/NoKeyInJSON.ets`
  - 当 `secret.json` 中没有任何密钥时显示的空态引导页。
- `model/TOTPModel.ets`
  - 定义 TOTP 列表项的数据结构（别名、类型、算法、周期等）。

### 3) 设置模块（`features/settings`）
- `pages/Settings.ets`
  - 页面容器，渲染 `SettingsItemView`。
- `view/SettingsItemView.ets`
  - 从 `rawfile/settings.json` 读取设置项配置，动态渲染列表。
  - 目前包含：
    - “按字母排序”开关（使用 `Preference` 持久化）
    - “导入和导出”（跳转 `ImportAndExport.ets`）
    - “关于”（跳转 `About.ets`）
- `view/ImportAndExport.ets`
  - 导入导出密钥与日志；与 `WriteToJSON`、文件系统能力配合。
- `view/About.ets`
  - 关于页面与反馈入口。

### 4) 公共能力 - 工具库（`common/utils`）
- `pages/Base32.ets`
  - 提供 Base32 解码；TOTP 密钥解析的基础。
- `pages/CatchSecretByScan.ets`
  - 调起扫码器并解析 otpauth URI，输出标准化的密钥参数对象。
- `pages/ProcessSecret.ets`
  - 对 otpauth 参数进行校验、标准化与格式化。
- `pages/WriteToJSON.ets`
  - 读写 `filesDir/secret.json`（密钥列表）；提供 `isExist`、`write` 等方法。
- `pages/Preference.ets`
  - 封装 ArkData 偏好 KV 的常见操作；用于设置项与免责声明状态存取。
- `pages/Logger.ets`
  - 统一封装 `hilog` 日志行为。

### 5) 公共 UI 组件（`common/uicomponent`）
- `pages/EditSecret.ets`
  - 新增/编辑密钥的通用弹窗，支持“扫码后填写/手动输入”两种路径；校验别名唯一性。
- `pages/Warning.ets`
  - 通用警告弹窗构件。

### 6) TOTP 能力（`common/totp`）
- `pages/GenerateTOTP.ets`
  - 生成 TOTP 的核心逻辑，负责时间步长、动态截取与取模计算。
- `pages/GenerateHMAC.ets`
  - 封装 HMAC 计算，提供 SHA1/256 等算法选择。（配合 `GenerateTOTP` 使用）

### 7) 资源与配置
- `AppScope/app.json5` 与 `products/phone/src/main/module.json5`
  - 应用与入口模块的元信息、图标、字符串资源引用与页面路由。
- `resources/.../element/*.json`、`rawfile/settings.json`
  - 多语言字符串、颜色、尺寸、设置项列表等。
- `build-profile.json5`、`oh-package.json5`
  - 工程构建与依赖。

## 运行时数据流（简述）
1. 首次进入，`Index.ets` 根据偏好弹出免责声明；随后读取 `secret.json` 判断是否已有密钥。
2. 首页 Tab：若有密钥，`HomePage` 使用 `GenerateTOTP` 周期性更新验证码；否则显示 `NoKeyInJSON`。
3. 新增密钥：通过扫码或手动输入 → `EditSecret` 校验与提交 → `WriteToJSON` 写入。
4. 设置 Tab：
   - “按字母排序”持久化到 `Preference`；
   - “导入和导出”调用文件能力读写备份；
   - “关于”显示应用信息与反馈入口。

## 设计要点
- 清晰分层：`products`（入口）/`features`（业务）/`common`（复用）
- 数据边界明确：`utils.WriteToJSON` 统一管理密钥存取；`Preference` 管理轻量状态
- UI 规范：统一使用 `SymbolGlyph` 渲染 Tab 图标；`Navigation + Tabs` 作为单根容器
- 可维护性：常量集中、工具分层、组件化弹窗，便于后续扩展
