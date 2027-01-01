# 参与贡献

感谢你愿意让「两三句」变得更好。

## 提交 Issue

- 请说明版本号（设置 → 关于我 可见）、手机型号与 Android 版本、复现步骤与预期结果。
- 不要在公开 Issue 中贴日记正文、备份文件、API Key 或其他隐私信息。

## 提交 Pull Request

1. 先开 Issue 说明要解决的问题，避免大改动方向不一致。
2. 保持本地优先、免费无广告、无统计埋点与零遥测；不要新增云端依赖、第三方域名或广告 SDK。
3. 情绪坐标、共现、小课与周报统计口径以本地确定性引擎为事实源，不放宽到由 AI 推断。
4. 新增功能需同时补测试，并在 PR 描述中写明验证结果；真机相关项如实标「待实测」。

本地门禁：

```bash
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --split-per-abi --no-pub
```

提交前请确认没有把 keystore、`android/key.properties`、API Key 或 APK 提交进 Git。涉及安全的问题请按 [SECURITY.md](SECURITY.md) 私下报告。
