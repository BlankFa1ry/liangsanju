# 心光 · Xinguang

> 一个本地优先、温柔克制的心理健康日记与情绪觉察应用。
> 记录此刻的心情，看见情绪的来处，并在需要时得到一句贴切的回应。

[![License: MIT](https://img.shields.io/badge/License-MIT-5B9A8B.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.50.4-5B9A8B.svg)](https://flutter.dev)
[![Platform: Android](https://img.shields.io/badge/Android-7.0%2B-5B9A8B.svg)](https://android.com)

---

## 为什么做心光

情绪记录与复盘是心理自我觉察的基础手段。心光刻意避开社区、排行榜、打卡压力等易诱发焦虑的机制，坚持三条原则：

1. **本地优先**：所有日记默认只存设备本机，无账号、无云端、无默认上传。
2. **知情授权**：AI 解读由用户自行配置接口，联网前明确告知；不配置也完全可用。
3. **陪伴而非诊断**：温和、非评判，不替代专业心理诊疗。

## 核心功能

| 模块 | 能力 |
|---|---|
| 日记记录 | 正文、整体心情 1~5 级只读自动判断、四大情绪方向 + 25 个日常白话词（最多 6 项、可跨类多选，一次选择即生成坐标）、Russell 二维坐标、自定义标签 |
| 情绪解读 | 本地情绪引擎（离线可用）+ 用户自配 API 的 AI 解读；按情绪类别匹配差异化共情与建议，危机信号统一中文显示「需要支持」 |
| 情绪可视化 | 情绪走势折线、Valence × Arousal 二维坐标散点雷达、心情等级与 Plutchik 情绪频次、关键词云 |
| 日记检索 | 正文/标签/情绪中文名全文检索、命中高亮、整体心情与标签组合筛选、一键清空；时间轴不再铺开情绪方向行（V3.3.2） |
| 动效与语言 | 统一动效规范（页面淡入上浮缩放、Tab 淡切、选中态过渡、心语淡入、卡片错落入场）；情绪急救含三层呼吸涟漪、相位文字淡切、进度条与完成反馈；系统「减少动态效果」时收敛为极短过渡；设置页提供语言与地区说明（当前内置简体中文） |
| 情绪急救箱 | 按最近一篇心情的 Russell 坐标推荐练习：4-7-8 放松呼吸、箱式呼吸、5-4-3-2-1 感官着陆（V3.2） |
| 心语收藏 | 主屏收藏、收藏夹回看、设为固定句（仅主屏）、3829 条离线心语库（V3.2）；**把任意笔记设为「我的心语」，随机回到主屏与桌面给自己一个惊喜（V3.4）** |
| 写作习惯 | 连续记录天数、近 30 天热力日历、常写时段分布 |
| AI 周报 | 用户显式授权后按自然周（周一至周日）汇总情绪趋势（未配置接口则生成本地统计周报），可删除 |
| 每日提醒 | 原生 AlarmManager 自续订定时通知，可自定义时间；系统通知/精确闹钟/电池优化一键自检 |
| 今日心语 | APP 主屏每日一句 + **桌面 4×1 单层折射材质小组件**（无叠加边框）；桌面由独立每日 00:05 闹钟 + 亮屏补偿驱动，按日期与组件 ID 伪随机换句，**强制不与主屏当日句当天重复**，并混入用户自有心语（V3.4） |
| 加密备份 | 导出直达手机「下载」目录；可选 PBKDF2 + AES-256-GCM 密码加密；支持合并/覆盖导入 |

## 情绪模型与理论依据

心光的情绪体系不是自创标签，而是基于两套情绪心理学经典框架：

- **Plutchik 情绪轮（Robert Plutchik, 1980）**：八种基本情绪——喜悦 Joy、信任 Trust、期待 Anticipation、惊讶 Surprise、悲伤 Sadness、厌恶 Disgust、愤怒 Anger、恐惧 Fear；另有 8 个中文高频复合状态（平静、疲惫、焦虑、委屈、释然、感恩、孤独、内疚）映射到基本情绪。
- **Russell 情感环形模型（James A. Russell, 1980）**：以 **效价 Valence（不悦 ↔ 愉悦）× 唤醒度 Arousal（平静 ↔ 激动）** 两轴定位情绪，对应「二维情绪雷达」。

本地情绪引擎以用户自评分为效价锚点，结合中文情绪词典识别具体类别，输出二维坐标并按情绪类别轮换差异化共情与建议；命中自伤/轻生风险词时优先展示心理援助热线（如全国心理援助热线 12356）。

## 技术架构

```
lib/
├── core/           # 主题、常量、动效规范、Plutchik 情绪目录、本地情绪引擎、关键词提取、筛选、抽句与调节模型
├── domain/         # Diary / AiAnalysis / AiConfig / WeeklyReport 实体
├── data/           # SQLite DAO、AI 服务、加密备份、安全存储、通知、语言配置、心语收藏、小组件通道
└── presentation/
    ├── providers.dart      # 全局状态编排
    ├── app_shell.dart      # 五 Tab 框架
    ├── pages/              # 时间轴 / 编辑 / 统计 / 情绪急救 / 洞察 / 设置 / 隐私说明
    └── widgets/            # 情绪选择器、分析结果卡、二维雷达、关键词云、习惯统计、心语收藏夹
android/app/src/main/
├── kotlin/.../MainActivity.kt            # Download 目录写入、小组件同步 MethodChannel
├── kotlin/.../XinguangWidgetProvider.kt  # 4×1 单层折射材质桌面小组件（文字亮度自适应）
├── kotlin/.../GlassWidgetRenderer.kt     # 单张圆角壁纸折射模糊合成（无叠加框）
├── kotlin/.../DailyReminder.kt           # 原生可靠定时闹钟与通知权限诊断
├── assets/affirmations.json              # 小组件离线心语库（与 Flutter 同份）
└── res/layout/widget_transparent_quote.xml
```

**主要依赖**：`sqflite`、`dio`、`flutter_secure_storage`、`provider`、`fl_chart`、`flutter_local_notifications`、`encrypt`、`crypto`、`file_picker`、`share_plus`、`uuid`、`intl`。

**数据版本**：SQLite v3（`diaries`、`ai_analyses`、`app_settings`、`weekly_reports`、`personal_quotes`），内置 v1 → v2 → v3 自动迁移，兼容旧版备份导入。

## 快速开始

### 安装 APK

1. 从 Releases 下载 **`xinguang-v3.4.0-arm64.apk`**（约 19 MB，推荐荣耀 Magic7 等 arm64 手机）传到手机安装；较老设备可用 `xinguang-v3.4.0.apk` 通用包（约 56 MB，内含 armeabi-v7a / arm64-v8a / x86_64 三套 Flutter 引擎，所以体积大）。均支持直接覆盖旧版升级；若已装 V3.3.2 arm64 包，请继续覆盖 arm64 包，勿用通用包降级覆盖。
2. 首次打开阅读隐私说明后进入主屏。
3. 可选：进入「设置」填写自己的 OpenAI 兼容 API；留空则使用本地情绪引擎，全程离线。

### 添加桌面 4×1 心语小组件

1. 在手机桌面空白处长按 →「添加小组件 / 窗口小工具」。
2. 找到「心光 · 今日心语」并添加到桌面（默认 4×1 单层折射玻璃，无叠加边框）。
3. 每天 00:05 自动按「当天日期 + 组件 ID」伪随机换一句，并强制排除主屏当天的心语；亮屏时若发现跨天也会补刷。APP 主屏「换一句」只改主屏，不会覆盖桌面组件；收藏夹设为固定句仅固定主屏。在任意日记右上「⋮」选「设为我的心语」，这句话也会偶尔出现在桌面与主屏，给自己一个惊喜。V3.3 起固定为单层折射材质，不再提供无效的样式切换开关。

> 平台边界：荣耀「通透控件 Kit」的液态玻璃仅面向应用内控件，桌面 AppWidget 由系统桌面以 RemoteViews 渲染，无法直接调用系统级折射特效。

### 配置 AI 接口（可选）

兼容 OpenAI Chat Completions 标准：`POST {Base URL}/chat/completions`。

| 服务商 | Base URL 示例 | 模型名示例 |
|---|---|---|
| DeepSeek | `https://api.deepseek.com/v1` | `deepseek-chat` |
| 通义千问 | `https://dashscope.aliyuncs.com/compatible-mode/v1` | `qwen-plus` |
| OpenAI | `https://api.openai.com/v1` | `gpt-4o-mini` |
| 本地 Ollama | `http://localhost:11434/v1` | `qwen2.5:7b` |

设置页提供「测试连接」按钮（仅发送 `hi`，不发送日记正文）。密钥仅存 Android Keystore。

## 后续迭代路线

围绕「用最简单的交互，让复杂的情绪理论变成看得懂、做得到的自我照顾」三阶推进，详见 `docs/13-V3.4桌面独立随机与笔记心语及情绪成长路线.md`：

| 阶段 / 版本 | 方向 | 计划内容 | 前置条件 |
|---|---|---|---|
| 已完成 V1–V3.4 | ① 看见 | 轻量记录、自动坐标、可视化、检索、情绪急救、桌面每日独立随机与笔记转心语 | 无，纯本地 |
| V3.5 | ② 读懂自己 | 「一句话读懂此刻」白话解释、情绪—场景共现复盘、一分钟情绪小课、月历视图 | 无，纯本地，不新增主屏按钮 |
| V3.6 – V4.0 | ③ 会照顾自己 | 急救「此刻三步」、「我的有效工具」、三分钟写作引导、给明天的自己、危机本地守护 | 复用本地引擎与自有心语表 |
| 可选 V4+ | 电脑端 / 平台增强 | Windows 桌面 exe（`sqflite_common_ffi`）；荣耀通透控件 Kit、桌面组件多尺寸、端侧加密同步 | 需 VS C++ 工具链 / 厂商 AAR / 用户明确授权后端；默认仍本地优先 |

## 本地开发

要求：Flutter 3.50.4+、Dart 3.14.4+、JDK 21+、Android SDK（Platform 36/37、NDK 28.2.13676358）。

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

重新生成心语库（修改 `tools/generate_affirmations.py` 后）：

```bash
python tools/generate_affirmations.py
```

> 建议在纯英文路径下保存源码，避免 Android Gradle/NDK 对中文父路径的编码问题。

## 隐私与安全

详见 [PRIVACY.md](PRIVACY.md)。核心要点：默认零联网、密钥存系统 Keystore、AI 上传前知情确认、备份可密码加密、不采集任何统计数据。

## 免责声明

心光提供情绪记录与陪伴式反馈，**不构成心理诊断或医疗建议**。如持续感到痛苦或出现危机想法，请及时联系身边信任的人、专业机构或拨打当地心理援助热线（如全国心理援助热线 12356）。

## 开源协议

[MIT License](LICENSE) —— 可自由使用、修改、分发与商用，仅需保留版权声明。欢迎 Issue 与 PR。

---

*愿你在这里，慢慢把自己找回来。*
