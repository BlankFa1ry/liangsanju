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
| 日记记录 | 正文、1–5 级自评、Plutchik 具体情绪多选（最多 3 项）、Russell 二维坐标、自定义标签 |
| 情绪解读 | 本地情绪引擎（离线可用）+ 用户自配 API 的 AI 解读；按情绪类别匹配差异化共情与建议 |
| 情绪可视化 | 情绪走势折线、Valence × Arousal 二维坐标散点雷达、心情等级与 Plutchik 情绪频次、关键词云 |
| 写作习惯 | 连续记录天数、近 30 天热力日历、常写时段分布 |
| AI 周报 | 用户显式授权后汇总近 7 天情绪趋势（未配置接口则生成本地统计周报） |
| 每日提醒 | 本地定时通知，可自定义时间（Android 13+ 需授予通知权限） |
| 今日心语 | APP 主屏每日一句 + **桌面透明文字小组件**，3829 条本地心语库，自动每日更新 |
| 加密备份 | 导出直达手机「下载」目录；可选 PBKDF2 + AES-256-GCM 密码加密；支持合并/覆盖导入 |

## 情绪模型与理论依据

心光的情绪体系不是自创标签，而是基于两套情绪心理学经典框架：

- **Plutchik 情绪轮（Robert Plutchik, 1980）**：八种基本情绪——喜悦 Joy、信任 Trust、期待 Anticipation、惊讶 Surprise、悲伤 Sadness、厌恶 Disgust、愤怒 Anger、恐惧 Fear；另有 8 个中文高频复合状态（平静、疲惫、焦虑、委屈、释然、感恩、孤独、内疚）映射到基本情绪。
- **Russell 情感环形模型（James A. Russell, 1980）**：以 **效价 Valence（不悦 ↔ 愉悦）× 唤醒度 Arousal（平静 ↔ 激动）** 两轴定位情绪，对应「二维情绪雷达」。

本地情绪引擎以用户自评分为效价锚点，结合中文情绪词典识别具体类别，输出二维坐标并按情绪类别轮换差异化共情与建议；命中自伤/轻生风险词时优先展示心理援助热线（如全国心理援助热线 12356）。

## 技术架构

```
lib/
├── core/           # 主题、常量、Plutchik 情绪目录、本地情绪引擎、关键词提取
├── domain/         # Diary / AiAnalysis / AiConfig / WeeklyReport 实体
├── data/           # SQLite DAO、AI 服务、加密备份、安全存储、通知、心语、小组件通道
└── presentation/
    ├── providers.dart      # 全局状态编排
    ├── app_shell.dart      # 四 Tab 框架
    ├── pages/              # 时间轴 / 编辑 / 统计 / 洞察 / 设置 / 隐私说明
    └── widgets/            # 情绪选择器、分析结果卡、二维雷达、关键词云、习惯统计
android/app/src/main/
├── kotlin/.../MainActivity.kt            # Download 目录写入、小组件同步 MethodChannel
├── kotlin/.../XinguangWidgetProvider.kt  # 透明文字桌面小组件
├── assets/affirmations.json              # 小组件离线心语库（与 Flutter 同份）
└── res/layout/widget_transparent_quote.xml
```

**主要依赖**：`sqflite`、`dio`、`flutter_secure_storage`、`provider`、`fl_chart`、`flutter_local_notifications`、`encrypt`、`crypto`、`file_picker`、`share_plus`、`uuid`、`intl`。

**数据版本**：SQLite v2（`diaries`、`ai_analyses`、`app_settings`、`weekly_reports`），内置 v1 → v2 自动迁移，兼容旧版备份导入。

## 快速开始

### 安装 APK

1. 从 Releases 下载 `xinguang-v2.0.0.apk` 传到 Android 7.0+ 手机并安装。
2. 首次打开阅读隐私说明后进入主屏。
3. 可选：进入「设置」填写自己的 OpenAI 兼容 API；留空则使用本地情绪引擎，全程离线。

### 添加桌面透明心语小组件

1. 在手机桌面空白处长按 →「添加小组件 / 窗口小工具」。
2. 找到「心光 · 今日心语」并添加到桌面。
3. 小组件无背景、仅半透明文字，每天自动切换到当日心语；在 APP 主屏点「换一句」会同步刷新。

### 配置 AI 接口（可选）

兼容 OpenAI Chat Completions 标准：`POST {Base URL}/chat/completions`。

| 服务商 | Base URL 示例 | 模型名示例 |
|---|---|---|
| DeepSeek | `https://api.deepseek.com/v1` | `deepseek-chat` |
| 通义千问 | `https://dashscope.aliyuncs.com/compatible-mode/v1` | `qwen-plus` |
| OpenAI | `https://api.openai.com/v1` | `gpt-4o-mini` |
| 本地 Ollama | `http://localhost:11434/v1` | `qwen2.5:7b` |

设置页提供「测试连接」按钮（仅发送 `hi`，不发送日记正文）。密钥仅存 Android Keystore。

## 本地开发

要求：Flutter 3.50.4+、Dart 3.14+、JDK 17+、Android SDK（Platform 35/36、NDK 28.2.13676358）。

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
