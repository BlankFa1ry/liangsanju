# 心光 APP 本地版本台账

本文件随 Git 仓库追踪，记录每个交付版本的源码提交、安装包元信息与 SHA256 校验值。
交付副本目录：`D:\dev\asr_work\dist\`（安装包），GitHub 仓库：`https://github.com/BlankFa1ry/liangsanju`（分支 `main`，源码在 `D:\dev\xinguang_app`）。

## 版本发布约定（每版必做）

1. 修改 `pubspec.yaml` 的 `version: X.Y.Z+N`，N 与上一版递增 1。
2. 运行门禁：`flutter analyze --no-pub`（0 issues）与 `flutter test --no-pub`（全通过）。
3. 构建两个包：
   - `flutter build apk --release --no-pub --split-per-abi --build-number N` → `app-arm64-v8a-release.apk`，versionCode 自动为 `2000+N`（如 `N=19` → `2019`）。
   - `flutter build apk --release --no-pub --build-number N` → `app-release.apk`，versionCode 为 `N`。
4. 复制为 `releases/xinguang-vX.Y.Z-arm64.apk` 与 `releases/xinguang-vX.Y.Z.apk`，记录 SHA256；**arm64 主推，通用包 versionCode 更低，不可覆盖安装到 arm64 包上**。
5. 写迭代说明 `docs/XX-...md`；把图标等二进制源归档到仓库（如 `tools/icon_archive/`）。
6. `git add -A && git commit`，随后 `git tag vX.Y.Z` 打轻量标签；更新本台账。
7. 任何由外部工具/其他 AI 改动源码或重建 APK 后，必须回到本流程补齐提交、标签、台账与说明，不得只留未提交改动与散落安装包。

## 版本台账

| 版本 | versionCode (arm64 / 通用) | Git commit / tag | 交付包与 SHA256 |
|---|---|---|---|
| V1.0.0 | —（早期单包） | 无对应提交（仓库自 V2.0.0 起始） | `xinguang-v1.0.0.apk` `a70eb5e8…af0fa463` |
| V2.0.0 | — | `a2da5d3` / `v2.0.0` | `xinguang-v2.0.0.apk` `0cc364a6…f86fae8` |
| V2.1.0 | — | `54e0f4e` / `v2.1.0` | `xinguang-v2.1.0.apk` `aa00ee38…fc2933` |
| V3.0.0 | — | `5878405` / `v3.0.0` | `xinguang-v3.0.0.apk` `3d4c84a1…79d307b` |
| V3.1.0 | — | `c6a265a` / `v3.1.0` | `xinguang-v3.1.0.apk` `24f6d725…ddc437f` |
| V3.1.1 | — | `66987e1` / `v3.1.1` | `xinguang-v3.1.1.apk` `9c05b7b7…b4cf7d` |
| V3.2.0 | — | `a06a594` / `v3.2.0` | `xinguang-v3.2.0.apk` `0996a4e1…af991` |
| V3.2.1 | — | `8ea93ed` / `v3.2.1` | `xinguang-v3.2.1.apk` `54b2dacb…7d23d` |
| V3.3.0 | — | `4ac1272` / `v3.3.0` | `xinguang-v3.3.0.apk` `795801e2…cc60d33` |
| V3.3.1 | 10（单包） | `e78ad7d` / `v3.3.1` | `xinguang-v3.3.1.apk` `c4ae4b73…89dd1be` |
| V3.3.2 | 2011 / 11 | `aec734d` / `v3.3.2` | arm64 `94999e46…4f04e35` · 通用 `19f2b934…a0445f17` |
| V3.4.0 | 2012 / 12 | `4f1e278` / `v3.4.0` | arm64 `b8e99e5e…4284dd` · 通用 `cf0058d6…89057b` |
| V3.5.0 | 2013 / 13 | `f89521d` / `v3.5.0` | arm64 `83542ff6…d41acb` · 通用 `404b4678…7f717b` |
| V3.6.0 | 2014 / 14 | `99c2767` / `v3.6.0` | arm64 `1ad2f5c4…038488` · 通用 `aa8abc90…f23ace` |
| V3.7.0 | 2015 / 15 | `8819d68` / `v3.7.0` | arm64 `b78e0e48…a2ecd06` · 通用 `bab0420c…42eceb` |
| V3.8.0 | 2016 / 16 | `2a78ce7` / `v3.8.0` | arm64 `f7756b35…e58727` · 通用 `0e78a649…0bd9` |
| V3.8.1 | 2017 / 17 | `1be6174` / `v3.8.1` | arm64 `deda3668…ece630` · 通用 `a7bb3053…80fd` |
| V3.8.2 | 2018 / 18 | `377d63e` / `v3.8.2` | arm64 `22dfd569…a4d7d3cfa0a2dc048` · 通用 `75081b19…fed4153` |
| V3.8.3 | 2019 / 19 | `7a09574` / `v3.8.3` | arm64 `303fc1cde7b30b06e53b87ceef6eea59ed64cc3dab93144c792a79dab0cfd94b` · 通用 `c875119a745741188527c650887db7c8da37b44ef1c5df76ab712e948676269a` |
| V3.8.4 | 2020 / 20 | `a2905a1` / `v3.8.4` | arm64 `decc5cb37dfb61791b15a7eda221b25ef57cdfdd47d5db94ac571f17361e1e69` · 通用 `7f82057bf3aee5ac6a7209edd837bf34b9879e14b67f42f6e32d32fb7602dfe2` |
| V1.1.0 | 2024 / 1024（arm64 / v7a） | `6e1dd22` / `v1.1.0` | arm64 `liangsanju-v1.1.0-arm64.apk` 62.6 MB · v7a `liangsanju-v1.1.0-armeabi-v7a.apk` 53.4 MB |
| V1.1.1 | 2028 / 1028（arm64 / v7a） | `v1.1.1` | arm64 `liangsanju-v1.1.1-arm64.apk` `fa576675755f33fde307ce8860056133f0b8f4f5347e1fabc2b697d60222c748` · v7a `liangsanju-v1.1.1-armeabi-v7a.apk` `c085ab887c79e14d1affef6a8030dce4c8f396ffe3e9950316a01a400ba88876` |

## 版本回退（已工具化并实测）

单一事实源为 `tools/release_manifest.json`（由 `tools/generate_manifest.py` 从磁盘 APK 与 Git 标签自动生成，记录每版 commit、tag、versionCode、APK 路径与 SHA256）。回退工具 `tools/rollback.py` **只读桌面交付目录，不覆盖任何文件；采用新建 `rollback/vX.Y.Z` 分支，不动 main、不用 reset --hard**。

```bash
python tools/rollback.py list                  # 列出全部版本与校验状态
python tools/rollback.py verify 3.8.2          # 校验该版源码/标签/APK SHA256/版本号
python tools/rollback.py plan 3.8.2            # 只打印回退计划
python tools/rollback.py checkout 3.8.2        # 精确回退源码并给出对应 APK 路径与 SHA256
python tools/rollback.py restore               # 回到 main 最新版（旧分支上用 .git/xg_rollback/rollback.py restore）
python tools/rollback.py check                 # 发布收口检查
```

回退前强制校验 commit、tag、APK SHA256 与 `pubspec.yaml` 版本号，任一不符即拒绝；工作区有未提交改动时拒绝回退。完整操作手册见桌面 `docs/22-V3.8.3-版本回退机制与操作手册.md`。

## 图标源归档

- V3.8.3 采用 N4 方案（深墨绿底 + 米白笔记本 + 金色星芒 + 书签），源图包与生成脚本归档于 `tools/icon_archive/v3.8.3-n4/`，与 `android/app/src/main/res/` 下的 12 个图标文件逐一哈希一致，可复现。
- 早期方案与对比板留在桌面 `design/` 目录，未纳入 Git（体量大、仅为探索稿）。

## 当前管理边界

- Git 仓库只覆盖源码与 `tools/icon_archive/`；`releases/` 安装包、`docs/` 迭代说明与 `design/` 完整设计稿保存在桌面工作区，不在仓库内。若换机或清理桌面，需另行备份这三个目录。
- `android/key.properties`、`*.keystore`、`.apk` 已列入 `.gitignore`，不会误提交密钥或大包。
