# 栖居联动 DormLink

> 主题三 · 智能宿舍自动化规则编排 · HarmonyOS 本地模拟型应用

## 一、作品简介

《栖居联动 DormLink》是一款**本地模拟型**宿舍智能联动规则编排 App。用户自定义环境阈值规则、注入 Mock 环境数据后，由规则引擎按优先级完成冲突裁决，驱动虚拟设备联动，并把每一次评估过程以「条件追踪 / 冲突裁决日志 / 设备变化 / 执行顺序」四分区完整留档；配置与历史通过 Preferences 本地持久化，冷启动可完整恢复。

## 二、功能概览

| 模块    | 能力                                                                                              |
| ----- | ----------------------------------------------------------------------------------------------- |
| 设备总览  | 灯光（OFF / ON / DIM）、风扇（OFF / LOW / HIGH）、空调（OFF / COOL / HEAT）、窗帘（CLOSED / HALF / OPEN）4 台设备状态卡片 |
| 环境注入  | 温度 0–45 ℃、湿度 10–95 %RH、照度 0–2000 lx 三路输入，越界自动钳制                                                 |
| 规则编排  | 5 条预置规则 + 自定义规则增删改启停；条件运算符 GT / GTE / LT / LTE / EQ，多条件 AND 组合                                  |
| 冲突裁决  | `PRIORITY_FIRST`：优先级高者优先接管同一设备，落选动作标记 SUPPRESSED 并记录裁决原因，绝不后写覆盖                                 |
| 执行日志  | 单次评估生成一条 ExecutionRecord，含条件追踪、日志条目、设备变化、执行顺序；最多保留 200 条，FIFO                                   |
| 场景演练  | 3 组预置场景一键加载并复评，直观验证冲突与调整效果                                                                      |
| 本地持久化 | Preferences 存储，白名单校验 + 异常回落默认配置，冷启动恢复完成后才渲染业务页                                                  |
| 可测试性  | 纯逻辑层零系统依赖，配套 Local Unit Test 覆盖规则引擎、环境钳制、规则校验、持久化与日志上限                                          |

## 三、开发环境

| 项                    | 版本 / 说明                             |
| -------------------- | ----------------------------------- |
| IDE                  | DevEco Studio 26.0.0.865（Windows）   |
| SDK                  | HarmonyOS SDK 26.0.0 Release，API 26 |
| targetSdkVersion     | `26.0.0`                            |
| compatibleSdkVersion | `6.1.1(24)`                         |
| 运行设备                 | 模拟器 HarmonyOS 7.0.0(26.0.0)（或同版本真机） |
| 语言 / 模型 / 状态管理       | ArkTS · Stage 模型 · 状态管理 V1          |
| 构建工具                 | hvigor / ohpm                       |

> 冻结约束：`targetSdkVersion` 与 `compatibleSdkVersion` 不得修改。

## 四、目录结构

```
entry/src/main/ets/
├── entryability/EntryAbility.ets     # 应用装配与生命周期
├── pages/Index.ets                  # 唯一主入口（Tabs 承载 4 页签）
├── pages/RuleEditPage.ets           # 规则编辑路由页
├── pages/LogDetailPage.ets          # 日志详情路由页
├── model/                           # 数据实体与预置常量
├── engine/                          # 规则引擎（纯函数）
├── environment/                     # Mock 环境数据源
├── repository/                      # 持久化接口与实现
└── viewmodel/                       # 视图模型与全局单例
entry/src/test/                      # Local Unit Test
```

## 五、命令行构建

首次拉取工程后先安装依赖：

```bash
ohpm install
```

在工程根目录执行构建：

```bash
cd /Users/yushu/DevEcoStudioProjects/MyApplication
export NODE_HOME=/Applications/DevEco-Studio.app/Contents/tools/node
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="$NODE_HOME/bin:/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin:/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains:$PATH"
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap --mode module -p product=default --no-daemon
```

出现 `BUILD SUCCESSFUL` 即构建成功，HAP 产物位于 `entry/build/default/outputs/default/`。

## 六、运行方法

1. 使用 DevEco Studio 打开本工程根目录，等待 Sync 完成。
2. 通过 **Tools → Device Manager** 启动 HarmonyOS 7.0.0(26.0.0) 模拟器，或连接同版本真机并开启开发者调试。
3. 选中 `entry` 模块，点击工具栏 **Run 'entry'**（▶），IDE 自动签名、编译、安装并拉起应用。
4. 命令行方式：先按第五节构建出 HAP，再执行 `hdc install <hap 路径>` 安装，随后在设备上点击「栖居联动」图标启动。
5. 本地单元测试：在 DevEco Studio 中右键 `entry/src/test/List.test.ets` → **Run 'List.test'**（需 IDE 的 Local Unit Test 运行环境）。

## 七、应用截图

>以下为截图位置占位。

| 页面          | 截图        |
| ----------- | --------- |
| 设备总览（首页）    | <img width="55" height="122" alt="image" src="https://github.com/user-attachments/assets/72ddd486-f476-445c-bd9d-a72067a37796" /> |
| 规则编排        | <img width="54" height="120" alt="image" src="https://github.com/user-attachments/assets/dffdcc8c-fcae-46e1-958c-b933d5047089" /> |
| 场景演练        | <img width="54" height="120" alt="image" src="https://github.com/user-attachments/assets/cb72e8d5-abb7-40b5-bc22-9fbbebc35945" />|
| 执行日志 / 日志详情 | <img width="53" height="123" alt="image" src="https://github.com/user-attachments/assets/24016dc8-b854-439b-a5e6-3551583b625b" />|

---

> 当前进度：项目基础设施（T01）已就绪；纯逻辑核心、Preferences 持久化与 UI 页面分阶段实现中。
