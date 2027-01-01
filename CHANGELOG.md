# 更新日志

本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [1.1.1] - 2027-01-01

主题：**V1.1.1 真机体验整改收口 —— 快速滑动更稳、四套主题整套换肤、每次切 Tab 重播列表错峰入场，并升级医生一页纸、分享卡与顶部玻璃轻提示**。`pubspec version: 1.1.1+28`（arm64 versionCode `2028` / armeabi-v7a versionCode `1028`）；数据库 `schemaVersion=3` 结构未变；沿用同一正式证书 SHA-256 `9f396d848c5a08ab6449e3f519a31aeb4a1f9b1bc4c0689e63821ba89b7a2748`，可覆盖 v1.1.0 / v1.0.2。未新增第三方 Dart 依赖、第三方域名、云端、社区、广告或遥测；离线优先，未配 AI Key 全部能力可用；情绪引擎、AI 边界、备份与小组件逻辑未放宽。

### 新增与改动
- **移除全站实时 BackdropFilter，修复快速滑动停屏白闪**：列表改用统一的 `XgMotion.listPhysics` 与 `XgScrollBehavior`；玻璃质感改由渐变、半透明填充、高光描边与柔光层实现，滑动更跟手，120Hz 更稳。
- **四套主题整套换肤**：`theme.dart` 为晨雾流光 / 暖杏日 / 暮蓝雾 / 墨夜静分别提供完整背景、四角光晕与主色派生；`paperBg / paperInk / paperSub / paperLine / paperBrand` 改为随主题切换的动态值，墨夜静使用深纸面；时间轴、趋势、急救、洞察、设置、编辑、隐私、阶段侧写、医生入口与预览页、分享卡等页面根节点统一监听主题，切换后整站一起刷新。
- **每次切回 Tab 重播列表错峰入场**：`motion.dart` 新增 `XgEntranceScope(epoch, active)`，`XgEntrance` 改为有状态 `AnimationController`，在 `didChangeDependencies` 读取所在 Tab 的递增 epoch 并重播；`AppShell` 为 5 个 Tab 维护 `_entranceEpoch`，切 Tab 时递增对应序号；页面缓存、滚动位置与输入状态全部保留，不靠销毁重建整页实现。
- **今日页与分享卡**：今日卡去掉横向光带与状态 B 的重复跳转按钮，恢复为轻量玻璃卡；今日一句分享卡重做，融入 N4 应用图标元素（深墨绿印记 + 米白日记本 + 金色四角星）、晨雾渐变、柔光水印、内描边与日期胶囊；今日时间流卡片紧凑化，正文摘要 + 情绪词与标签同行 + 底部快捷操作，信息密度更高。
- **顶部玻璃轻提示替换黑底 SnackBar**：新增 `xg_toast.dart`，全站 29 处提示统一为顶部晨雾玻璃胶囊 `XgToast`，顶部滑入、2.4 秒自动收，成功 / 出错配色区分，不再遮挡底部操作。
- **定版动效逐项落地**：新增 `xg_reactive.dart`，包含 `XgRippleBurst`（三圈柔光扩散）、`XgPopIn`（情绪词逐个弹入）、`XgPressScale`（按压回弹）；底栏滑块改 `AnimationController.unbounded` + `SpringSimulation(XgSpring.bouncy)` 果冻拉伸；收藏心语星标柔光、情绪词选中涟漪、`_WriteButton` 弹簧回弹与松手光圈、`XgButton` 松手光晕统一补齐。
- **情绪急救**：呼吸训练完成区新增 `_DoneCelebration`（八星点 + 对勾 +「做完了，谢谢你照顾自己」+ 玻璃反馈卡 + tonal「记下此刻」）；完成态列表底部留出 168 底栏内边距，保证「记下此刻」可滚出来点到；「现在开始」改 tonal 按钮。
- **洞察与求助**：洞察页重排为「一分钟小课 → 这一阶段的你 / 场景与情绪 → 每周回顾 → 按周回看 → 带去求助」；「给医生看的一页纸」重写为冷白摘要纸（品牌胶囊、日期、三瓦片、`_MiniTrendPainter` 折线面积、情绪胶囊、4 周频率条、自述摘录、隐私说明）；入口改玻璃卡；「导出 PDF」改 tonal、「导出图片」改 ghost。
- **编辑页与设置页**：编辑页「写完了 / 保存」改 tonal + 图标、高度 48；设置首页加入 `XgEntrance` 错峰入场，二级详情页统一 `XgBackdrop` + `SingleChildScrollView` + 自绘 `_XgSwitchTile`，版本文案同步 V1.1.1。
- **测试同步**：新增 `test/v111_feedback_test.dart`、`test/v111_round2_feedback_test.dart`；`test/app_smoke_test.dart` 新增「每次切回 Tab，列表卡片的错峰入场都会重播」用例（今日 → 设置 → 今日，覆盖二次切回并校验 Opacity 从 <1 动画回 1）；同步更新 `test/v10_visual_motion_test.dart`、`test/v102_fixes_test.dart`。
- **文档与仓库同步**：README 按 `relevant-to-me` 仓库结构重整为「核心亮点 / 设计原则 / 它能做什么 / 界面预览 / 分享 / 下载与校验 / 快速开始 / 技术栈 / 工程结构 / 常见问题 / 隐私与数据 / 测试与文档索引 / 参与与支持 / 许可证」；新增本 CHANGELOG；PRIVACY 权限表补齐麦克风、精确闹钟、开机恢复与震动说明；APK 仅作为 Release 附件发布，不提交进 Git。

### 验证
- `flutter analyze --no-pub`：**No issues found**（0 error / 0 warning）。
- `flutter test --no-pub`：**155 通过 / 0 失败**（未删旧测试；新增 Tab 入场重播回归 1 项与 V1.1.1 两轮真机反馈回归）。
- `flutter build apk --release --split-per-abi --no-pub` 成功：arm64 `liangsanju-v1.1.1-arm64.apk` 65,662,938 字节（约 62.6 MB，versionCode `2028`）；armeabi-v7a `liangsanju-v1.1.1-armeabi-v7a.apk` 55,997,568 字节（约 53.4 MB，versionCode `1028`）；versionName 均为 `1.1.1`，包名 `com.xinguang.xinguang_app`。
- `apksigner verify --print-certs`：证书 SHA-256 `9f396d848c5a08ab6449e3f519a31aeb4a1f9b1bc4c0689e63821ba89b7a2748`，与 v1.1.0 一致，可直接覆盖安装。
- APK SHA-256：arm64 `fa576675755f33fde307ce8860056133f0b8f4f5347e1fabc2b697d60222c748`；armeabi-v7a `c085ab887c79e14d1affef6a8030dce4c8f396ffe3e9950316a01a400ba88876`。
- 真机待实测：最终发布包的快速滑动 120Hz 观感、切 Tab 入场重播观感、四套主题真机观感、流式语音延迟与识别准确度；其余核心页面交互已在真机预览版体验确认。

## [1.1.0] - 2027-01-01

主题：**V1.1.0 晨雾流光 —— 通透玻璃视觉定版、语音边说边出字实时转写与全站动效统一**。`pubspec version: 1.1.0+24`；沿用同一正式证书 SHA-256 `9f396d848c5a08ab6449e3f519a31aeb4a1f9b1bc4c0689e63821ba89b7a2748`，可覆盖 V1.0.x。

### 新增与改动
- **晨雾流光视觉定版全站落地**：四段晨雾渐变 + 四角柔光晕；主卡、设置大卡、洞察、统计、时间轴、急救、编辑、二级详情页与底部弹层统一为通透玻璃卡（52% 白 + 背景模糊 + 高光白边 + 26 圆角）。V1.1.1 起移除实时 BackdropFilter，以渐变、高光边与半透明填充保持质感并提升滑动性能。
- **语音边说边出字**：`MainActivity.kt` 使用 sherpa `OnlineStream`，`startRecording` 返回 `{path, session}`，`recordLoop` 逐块送入 `asrExecutor` 解码并回调 `partial / final / error`；`VoiceNoteService` 新增 `asrEvents / currentSession`；`EditorPage` 录音时文字实时续写正文、红点 + 声波 + 取消 / 停止、收尾中状态、失败提示保留录音并支持手动「转成文字」兜底；停止后停笔 1.2 秒自动触发情绪识别。
- **8 组动效**：底栏玻璃滑块、卡片错峰上浮入场、按钮 / 麦克风按压回弹、选择胶囊轻弹、呼吸球 8 秒周期与渐变、实时转写红点与声波、星标涟漪、完成星点。
- **日历语义色**：「有记录」= 心情色底（透明度 .38）+ 同色圆点（当天多篇取平均）；「未记录」= 半透浅白空格 + 无圆点；新增图例与说明；趋势页仍按心情分色。
- **测试**：新增 3 项流式转写 UI 测试，总测试数 146 项全过。

### 验证
- `flutter analyze --no-pub`：0 issue；`flutter test --no-pub`：146 项全部通过。
- `flutter build apk --release --split-per-abi`：arm64 62.6 MB / armeabi-v7a 53.4 MB；Release id `506370383`；APK 副本 `liangsanju-v1.1.0-arm64.apk`、`liangsanju-v1.1.0-armeabi-v7a.apk`。
- 真机待实测：实时字幕延迟、识别准确度与停止收尾耗时在荣耀 Magic7 上实测确认。
