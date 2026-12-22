# 《栖居联动 DormLink》报告插图 · 图释与规范说明

> 适用报告插图：**图2.1 系统架构图**、**图3.1 模块业务流程图**
> 图6.1「应用运行效果」与图6.2「数据恢复与集成结果」为**真实模拟器截图**（模拟器 `127.0.0.1:5555`，1280×2832），已归档在本目录，清单与契约比对见 **§8**。
> 本目录中的 4 个 Mermaid 图（`docs/*.mermaid`）与 `docs/系统架构设计.md` 中的图保留为**工程文档**，报告正文只引用下面的两张 SVG/PNG 插图。

---

## 1. 文件清单与尺寸

| 文件 | 格式 | viewBox | 物理尺寸 | 像素尺寸（PNG） |
|---|---|---|---|---|
| `docs/figures/fig2-1-system-architecture.svg` | 纯 SVG（无 Markdown 围栏、无 Mermaid 语法） | `0 0 1000 1240` | `146mm × 181mm` | — |
| `docs/figures/fig2-1-system-architecture.png` | 白底位图 | — | 同上 | `1800 × 2232 px` |
| `docs/figures/fig3-1-business-flow.svg` | 纯 SVG | `0 0 1000 1390` | `146mm × 203mm` | — |
| `docs/figures/fig3-1-business-flow.png` | 白底位图 | — | 同上 | `1800 × 2503 px` |
| `docs/figures/figure-notes.md` | Markdown | — | — | — |

**换算基准**：`1000 viewBox 单位 = 146mm`，故 `1 单位 = 0.146mm = 0.414pt`。主文字 `17–20 单位 ≈ 7.0–8.3pt`，注释 `10.5–13 单位 ≈ 4.3–5.4pt`；线宽 `1.2–2.0 单位 ≈ 0.50–0.83pt`，符合「A4 单栏宽 415pt / 146mm、线宽 0.5–1pt」的要求。所有元素按整数网格坐标对齐，布局自上而下，无连线交叉。

---

## 2. 采用的规范名称与版本

| 图 | 规范 | 版本 / 出处 |
|---|---|---|
| 图2.1 | **OMG UML 2.5 组件图（Component Diagram）** + 经典**三层分层架构**（Presentation / Business Logic / Data） | OMG UML 2.5，`formal/15-03-01`；结构化分类器、接口、依赖、实现与组合语义 |
| 图3.1 | **ISO 5807:1985 流程图符号** + **OMG UML 2.5 活动图（Activity Diagram）** 语义 | ISO 5807:1985《信息处理—数据、程序和系统流程图、程序网络图和系统资源图的文档符号与约定》；UML 2.5 的 Initial Node / Activity Final Node / Action / Decision / Merge / Guard / Control Flow |

**统一绘图约束**：黑白单色为主，仅用 `#efefef` / `#f6f6f6` / `#f4f4f4` 极浅灰区分层标题、本人负责注释框与异常分支框；无渐变、阴影、发光、霓虹色、emoji、卡通图标或装饰性背景；箭头为实心三角或开放式标准箭头；字体族 `Arial, "PingFang SC", "Heiti SC", "Songti SC", sans-serif`；图例与注释框置于图下方/左栏。

---

## 3. 图2.1 系统架构图 · 图释（报告正文可引用）

> 图2.1 依 UML 2.5 组件图与经典三层架构绘制：表示层 M6/M8、业务逻辑层 M1/M2/M3/M5、数据层 M4/M7。«component» 矩形与右上角组件图标表示组件，棒棒糖与插座为提供/需求接口，虚线开放箭头为依赖，虚线空心三角为实现，实线菱形为组合。带序号①—⑦的实线箭头沿「调整环境→评估→裁决→写日志→持久化」标注数据名，并标出冷启动恢复方向；实心方块与注释框说明全部模块由本人独立完成。

**关键符号清单**

| 符号 | 规范含义 | 图内用途 |
|---|---|---|
| `«component»` 矩形 + 右上角 UML 组件图标（左侧两个小凸出矩形） | UML 组件 | M1–M8 共 8 个组件 |
| 棒棒糖 ○（空心圆 + 短杆） | 提供接口 Provided Interface | `PreferencesStateRepository` 提供 `IStateRepository` |
| 插座 ⊂（半圆弧） | 需求接口 Required Interface | `DormLinkViewModel` 的 `«required» IStateRepository`；数据层的 ball-and-socket 装配 |
| `- - ▷` 虚线开放箭头 | 依赖 Dependency | M5→M2、M1→M2、M7→内存替身 |
| `- - ▷\|` 虚线空心三角 | 实现 Realization | `InMemoryStateRepository ..\|> IStateRepository` |
| `◆—` 实心菱形 | 组合 Composition | `M5 ◆— AppState`、`AppState ◆— ExecutionRecord`（`0..200`） |
| `──▶` 实线箭头 + 圆圈序号 ①—⑦ | 数据流 / 调用（线上标数据名） | ① `onEnvChange` ② `setField/clamp` ③ `EvaluateInput` ④ `EvaluationResult` ⑤ `AppState` ⑥ `app_state(JSON)+flush()` ⑦ `load()→await restore()` |
| `«interface»` / `«datastore»` / `«data»` / `«test partition»` / `«singleton»` | UML 构造型 / 分区 | 接口分类器、Preferences 存储、数据结构、测试替身分区；`AppContext` 单例标注于 M5 框右上 |
| `■` 实心方块 + `«本人负责：全部模块（独立完成）»` 注释框 | 统一责任标记与图例 | 每个组件左上角统一标记，右下注释框写明「独立完成，全部模块由本人设计、编码与集成」（对齐报告正文 §2.1 插图要求） |
| 灰底选项卡 + 虚线水平分隔线 | 三层分区 | Presentation / Business Logic / Data |
| 图例右栏「报告正文四层 ↔ 本图 UML 三层」对照表 | 图文一致性说明 | 界面层→表示层；状态编排层→业务逻辑层；业务与数据层→业务逻辑层+数据层；应用入口与测试层→表示层+数据层 |
| 图例左栏「纯逻辑红线 / 系统依赖收敛」 | 分层红线说明 | M1/M2/M3/M5 + M4 接口与替身零 `@ohos.*`/`@kit.*`；系统依赖仅 M4 实现 / M6 / M8 |

**与报告正文 §2.1「点击一次评估」调用链的对应**（图内以模块级数据流呈现，逐字链见此）：
`EnvSlider`（松手时：`onChange` + `SliderChangeMode.End/Click`） → `Index.handleEvaluate()` → `await DormLinkViewModel.runEvaluation()`（注入 `clock()` / `idGen()` 生成 `now`、`recordId`，组装 `EvaluateInput`）→ `RuleEngine.evaluate()` → `EvaluationResult`（`nextDevices` + 1 条 `ExecutionRecord`）→ VM 更新唯一 `AppState`、追加并裁剪记录、`await save(state)` → `Index.getState()` / `getLastResult()` / `syncFromModel()` 整体重赋值全部 `@State` → 4 张设备卡、结果摘要条、日志列表同步重绘 + Toast 反馈命中数/变化数/冲突数。图内 ①—⑦ 与之语义一致。

---

## 4. 图3.1 模块业务流程图 · 图释（报告正文可引用）

> 图3.1 依 ISO 5807:1985 与 UML 2.5 活动图绘制一次规则评估：实心圆起始、圆角矩形活动、菱形判断与汇合、牛眼终止。主干自环境 clamp、筛选 enabled 且条件全通过的规则、展开候选、按 `priority DESC → ruleId ASC → actionIndex ASC` 排序赋 seq、同设备冲突裁决、生成 ExecutionRecord、records 上限 200 FIFO、await save 到 UI 刷新。右侧浅灰框给出越界钳制、`rejected=true`、无命中、记录超限等边界与异常分支。

**关键符号清单**

| 符号 | 规范含义 | 图内用途 |
|---|---|---|
| 实心圆 ● | 起始 Initial Node | 流程起点 |
| 牛眼 ◉（外环 + 实心内核） | 终止 Activity Final Node | 主流程终点；异常分支终点 |
| 圆角矩形 | 活动 / 动作 Action | A1–A14 全部活动 |
| 大菱形 ◇ | 判断 Decision，分支标 `[条件]` / `[else]` / `[是]` | D1 越界、D2 非法快照/规则、D3 无命中、D4 同态判定、D5 记录超限 |
| 小菱形 ◇ | 汇合 Merge | M1 / M2 / M3 三处汇合 |
| 实线实心箭头 → | 控制流 Control Flow | 主干与分支流向 |
| 浅灰圆角框 | 边界 / 异常分支 | EX-01 clamp、EX-01/02 `rejected=true` 与 `validateRule()`、EX-03 无命中、EX-05 FIFO |
| 虚线框 + 虚线连接线 | UML 注释 Note | EX-04 损坏回落 / EX-06 `onBackground flush()` 注释，连至 `await save` 活动；右栏 `«example» 场景 A` 算例注释框 |
| `«M1»`…`«M8»` 构造型 + 左栏「参与方 / Partition」图例 | 参与方标注 | 每个活动标明所属模块；左栏列出全部 8 个模块 |
| `«example» 场景 A（PRD 7.5）` 虚线注释框 | 具体算例（对齐报告正文 §3.1） | `32 / 78 / 120` → 命中 `R3, R2, R1` → `entries=6`（APPLY 4 / SUPPRESSED 2）、`executionOrder=[1,2,3,6]`、`conflictCount=2`、终态 `light=DIM / fan=HIGH / ac=COOL / curtain=HALF` |

**与报告正文 §3.1 语义的补充对齐**：A1 起点写为「加载预设场景 / 拖动滑杆（Slider 仅松手时提交）」，覆盖报告正文「用户从加载场景或拖动滑杆开始」；A6 写为「筛选 `enabled=true` 且全部条件 passed（AND）」，对应「仅当一条规则的所有条件均通过时才纳入命中集合」；`NO_CHANGE` 分支写明「不产生 `DeviceChange`」，对应「设备已处于目标状态时产生 `NO_CHANGE` 而不产生设备变化」。

**至少两条边界 / 异常分支（对应 PRD 第 4 章）**

1. **越界 clamp（EX-01 / T06）**：D1 `[越界 / 非 isFinite]` → `clamp()` 钳到 7.2 合法区间 + Toast「已限制在 X–Y 范围」→ 汇合 M1 回主干。
2. **非法规则或非法快照（EX-01 / EX-02）**：D2 `[非法快照 / 非法规则]` → `rejected=true` 空 `record`、不追加日志/不写盘/设备不变；`validateRule()` 未过则字段级红字拒绝保存 → 牛眼终止。
3. **无命中（EX-03 / T04）**：D3 `[matchedRules 为空]` → 仍生成 1 条 `ExecutionRecord`（`matchedRuleIds=[]`、`entries=[]`、设备不变）→ 汇入记录组装。
4. **记录膨胀（EX-05 / T10）**：D5 `[records > 200]` → FIFO 淘汰最旧、序列化前再裁剪 → 汇合 M3。
5. EX-04 / EX-06 以 UML 注释与左栏对照表给出，与 `await save` 活动相连。

---

## 5. PNG 导出方式

- 转换器：`/opt/homebrew/bin/rsvg-convert`，版本 **2.63.2**（librsvg；cairo 1.18.6 / pango 1.58.2 / harfbuzz 14.6.0 / fontconfig 2.18.3）。
- 命令：
  ```
  rsvg-convert --width=1800 --background-color=white -o fig2-1-system-architecture.png fig2-1-system-architecture.svg
  rsvg-convert --width=1800 --background-color=white -o fig3-1-business-flow.png fig3-1-business-flow.svg
  ```
- 白底、宽 1800 px（≥1600 px 要求）。输出像素：图2.1 `1800 × 2232`、图3.1 `1800 × 2503`。本机 `inkscape`、`cairosvg`(Python)、`magick/convert` 均缺失；`qlmanage` 可用，但白底与分辨率控制不如 `rsvg-convert`，故未采用。
- 自检：两张 SVG 均不含 `linearGradient` / `radialGradient` / `feGaussianBlur` / `filter` / `drop-shadow` / emoji。
- **题注已从 SVG/PNG 中移除（2026-11-15）**：报告 Word 里图下方另有真实文本题注段（居中），图内不再重复绘制题注；viewBox 相应收紧（图2.1 → 1180、图3.1 → 1326），PNG 同步重导出（图2.1 1800×2128、图3.1 1800×2375）。

---

## 6. 与冻结契约的一致性自检

| 项 | 结果 |
|---|---|
| 模块划分 M1–M8 | 与 PRD 5.1、`docs/系统架构设计.md` §2 一致；两图均完整出现 M1–M8 编号与名称 |
| 数据实体与字段 | `EvaluateInput` / `EvaluationResult` / `ExecutionRecord` / `AppState` / `ActionCandidate` / `conditionTraces` / `entries` / `deviceChanges` / `executionOrder` / `conflictCount` / `matchedRuleIds` / `rejected` / `nextDevices` / `suppressedByRuleId` / `reason` / `IStateRepository`，与 PRD 3.1 / 5.2 / 7.4 逐字一致 |
| `seq` 契约 | 图3.1 A8 明确写 `priority DESC → ruleId ASC → actionIndex ASC` 与「全量候选（含 SUPPRESSED / NO_CHANGE）从 1 赋 seq」；A9 写「同 deviceId 首候选为 winner，其余 SUPPRESSED + suppressedByRuleId + reason」；A11 写 `executionOrder`。**全图无「后写覆盖 / LAST_WRITE_WINS」语义** |
| 枚举与状态值 | `APPLY` / `NO_CHANGE` / `SUPPRESSED`、`enabled=true`、`rejected=true`、`priority` 数值越大越优先，与 PRD 7.4 一致 |
| 环境与设备 | `clamp(field, value)`、`isFinite`、7.2 区间、Slider **仅松手时提交**（本 SDK 无 `onChangeEnd`，用 `onChange` + `SliderChangeMode.End/Click`）、`PRIORITY_FIRST`，与 PRD 7.2 / EX-01 / 8.3 一致 |
| 持久化 | `dormlink_state` / `app_state` / `app_state_backup` / `schemaVersion=1`、`put + flush`、records 200 FIFO、`await save()` 先落盘再反馈、`onBackground flush()`，与 PRD 8.2 / 8.3 / EX-05 / EX-06 一致 |
| 边界与异常 | EX-01~EX-06 在图3.1 左栏逐条列出，主干/分支均有对应处理，与 PRD 第 4 章一致 |
| 本人负责 | 图2.1 右下 `«本人负责：全部模块（独立完成）»` 注释框 + 每个组件左上角统一 `■` 标记，注释框写明「独立完成，全部模块由本人设计、编码与集成」，与 PRD 5.1 / 第 10 章及报告正文 §2.1 插图要求一致 |
| 报告正文对齐 | 图2.1 图例右栏给出「四层 ↔ 三层」对照表并补 `AppContext «singleton»`；左栏给出「系统依赖仅 M4/M6/M8」红线；图3.1 补「加载预设场景」入口、AND 判定与场景 A 算例注释框，逐项对齐 `docs/报告正文.md` §2.1 / §2.2 / §3.1 |
| 题注 | `图2.1  系统架构图`、`图3.1  模块业务流程图` 逐字一致（双空格） |
| **结论** | **未改动任何字段名、枚举值、函数签名、优先级或 seq 编号规则** |

---

## 7. 需说明 / 未完全按字面满足之处

1. **分层数口径：主理人裁定「图保持 UML 三层，正文 §2.1 加视角衔接说明，图内对照表保留」**。图2.1 保持 `Presentation / Business Logic / Data` 经典三层结构、UML 符号与 ①—⑦ 数据流一律不动；报告正文 §2.1 的「四层」为**职责视角**，图为 **UML 建模视角**，二者并存属学术报告常规做法，由 PM 在正文加一句视角衔接说明与图例对照表呼应；§2.2 表2.1 按实现特性分组，不强行套三层。图2.1 图例右栏保留「报告正文四层 ↔ 本图 UML 三层（对照）」四行映射表：**界面层→表示层；状态编排层→业务逻辑层；业务与数据层→业务逻辑层+数据层；应用入口与测试层→表示层+数据层**。M1–M8 在两图中均完整覆盖，语义无遗漏。
2. **泳道（Partition）未绘成实体竖向分隔带**：改用左栏「参与方 / Partition」图例 + 每个活动框内 `«M1»`…`«M8»` 构造型标记来区分参与方，以避免跨分区连线交叉。UML 2.5 中 Partition 为**可选**元素，此项不影响规范符合性；若主理人要求严格泳道，可追加 3 条竖向分隔线与列头（不影响任何符号语义）。
3. **ball-and-socket 装配的跨层连接线未画全**：图2.1 把棒棒糖—插座装配画在数据层 `IStateRepository` 与 `PreferencesStateRepository` 之间（短距离、无交叉），M5 的 socket 单独以 `«required»` 标注；未画从 M5 跨两层到数据层的 assembly 长连线，因为它会与 ①—⑥ 数据流交叉。接口的提供/需求语义仍由装配符号、虚线依赖与图例完整表达。
4. **字体为 fallback 链而非嵌入字体**：SVG 指定 `Arial / PingFang SC / Heiti SC / Songti SC`，中文按黑体渲染（符合「中文可用宋体/黑体、英文 Arial」）；若报告模板强制正文宋体 + 英文 Times New Roman，需在 Word 中把图作矢量插入后统一字体设置，或直接替换 SVG 的 `font-family`。SVG 本身不内嵌字体文件。
5. **图3.1 物理高度 203mm**，接近 A4 单页可用高度，建议整图单页放置；若排版必须缩小，应整体等比缩放（保持 `viewBox` 不变，只改 `width`/`height`），注意文字会随之变小。
6. 图6.1 / 图6.2 为**真实模拟器截图**，已归档于本目录，清单与逐项契约比对见 §8。

---

## 8. 图6.1 / 图6.2 真实运行截图（已归档，可直接插入报告）

采集条件：HarmonyOS 模拟器 `127.0.0.1:5555`，未签名 HAP `hdc install -r` → `aa start`，原生分辨率 1280 × 2832。均**实测截图**，非示意。

| 文件 | 对应图位 | 内容要点 |
|---|---|---|
| `fig6-1-a-dashboard-scene-a.jpeg` | 图6.1 | 场景 A 联动后看板：灯光 `DIM`、风扇 `HIGH`、空调 `COOL`、窗帘 `HALF`；`32 ℃ / 78 %RH / 120 lx`；摘要「命中 3 条规则 · 4 台设备变化 · 2 处冲突」 |
| `fig6-1-b-rules.jpeg` | 图6.1 | 规则页：5 条规则名称与 PRD 7.3 逐字一致（夜间补光 / 高温制冷 / 高温高湿强排 / 低温暗夜取暖 / 日间采光节能）、优先级徽标 P30–P80、`Toggle` 启停、竞争提示 |
| `fig6-1-c-scenes-drill.jpeg` | 图6.1 | 场景页：3 张场景卡名称与 PRD 7.5 一致（A 酷暑高湿夜 / B 低温暗夜 / C 清朗日间）+ 加载并演练 + 重置 + 连续演练开关 |
| `fig6-1-d-logs.jpeg` | 图6.1 | 日志列表：时间/场景/命中·变化·冲突数，冲突条目高亮 |
| `fig6-1-e-log-detail-conflict.jpeg` | 图6.1 | 日志详情四分区（触发条件 / 设备变化 / 执行顺序 / 冲突裁决） |
| `fig6-2-coldstart-restored.jpeg` | 图6.2 | 强停（`aa force-stop`）后冷启动：设备（DIM/HIGH/COOL/HALF）、环境（32/78/120）、历史日志全部还原；摘要条显示「已恢复上次状态 · 历史日志 1 条」（两态区分修复后重拍） |

### 8.1 图6.1 与 PRD 冻结契约的逐项比对（场景 A，`32 / 78 / 120`）

| PRD 7.5 预期 | 截图实测 | 结论 |
|---|---|---|
| 命中 `R3, R2, R1` | 摘要「命中 3 条规则」；详情页列 R1/R2/R3 条件通过 | ✅ |
| `entries=6`（APPLY 4 / SUPPRESSED 2） | 设备变化 4 条 + 冲突裁决 2 条 = 6 | ✅ |
| `executionOrder=[1,2,3,6]` | 执行顺序 `#1 → #2 → #3 → #6` | ✅ |
| `conflictCount=2` | 摘要「2 处冲突」；`#4 R2 空调→COOL`、`#5 R2 风扇→LOW` 均「被 R3 抑制」 | ✅ |
| 终态 `light=DIM, fan=HIGH, ac=COOL, curtain=HALF` | 四张设备卡逐一相符 | ✅ |
| 抑制原因可读 | 「同设备冲突，R3(80) 优先于 R2(60)」 | ✅ |
| `deviceChanges` 4 条且与 `executionOrder` 同序 | 空调 `#1`、风扇 `#2`、窗帘 `#3`、灯光 `#6`，均 `OFF→*` / `CLOSED→HALF` | ✅ |

### 8.2 图6.2 两态区分修复记录（已修复并重拍）

早期版本冷启动恢复截图中摘要条曾显示「本轮无规则触发」，与「已恢复历史日志」语义矛盾。原因是 `lastResult` 未（也不应）持久化——`AppState`(E10) 冻结字段中无该字段；界面把「本次会话尚未评估」误当成了 EX-03 的「评估后零命中」。

**已修复**（冻结契约未动，仅 UI 文案层）：`ResultSummary` 现按三态显示——

1. 无评估结果且有历史日志 → 「已恢复上次状态 · 历史日志 N 条」
2. 无评估结果且无历史日志 → 「尚未评估 · 点击『执行一次评估』开始」
3. 有评估结果 → 按 EX-03 语义，仅当 `matchedRuleIds` 为空时才显示「本轮无规则触发」

修复后重新构建（13/13 单测通过）→ 卸载重装全新冷启动 → 场景 A 演练生成日志 → `aa force-stop` 强停 → 冷启动重拍 `fig6-2-coldstart-restored.jpeg`。三态均已实测验证（态 1 见 fig6-2，态 2 与态 3 分别在修复验证过程中截图确认）。
