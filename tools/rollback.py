#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""心光 APP 版本校验与回退工具（单一事实源：tools/release_manifest.json）。

设计原则：
1. 只读桌面交付目录，绝不移动、覆盖或删除任何 APK / 文档。
2. 回退采用新建/切换 rollback/vX.Y.Z 分支，不 reset --hard、不丢任何提交。
3. 回退前强制校验 commit、tag、APK SHA256 与目标 pubspec 版本；任一不符即拒绝。

用法：
  python tools/rollback.py list                 列出全部版本与可回退状态
  python tools/rollback.py verify 3.8.2         校验指定版本的源码与安装包一致性
  python tools/rollback.py plan 3.8.2           仅打印回退计划，不改动工作区
  python tools/rollback.py checkout 3.8.2       精确回退到该版本源码（不动 main）
  python tools/rollback.py restore              回到 main 最新版
  python tools/rollback.py check                发布收口检查（防漏提交/漏台账）
"""

from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

def _find_repo(script: Path) -> Path:
    """脚本既可能在 tools/ 下，也可能作为副本在 .git/xg_rollback/ 下。"""
    for cand in (script.resolve().parent, *script.resolve().parent.parents):
        if (cand / ".git").exists():
            return cand
    return script.resolve().parent.parent


REPO = _find_repo(Path(__file__))
MANIFEST = REPO / "tools" / "release_manifest.json"
SAFE_DIR = REPO / ".git" / "xg_rollback"
PUBSPEC = REPO / "pubspec.yaml"


def git(*args: str, check: bool = True) -> str:
    p = subprocess.run(
        ["git", *args],
        cwd=REPO,
        text=True,
        encoding="utf-8",
        capture_output=True,
    )
    if check and p.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)} 失败：{p.stdout}{p.stderr}".strip())
    return p.stdout.strip()


def load_manifest() -> dict:
    """回退到旧分支时工作区可能没有最新版清单，按优先级回退读取副本。"""
    for candidate in (MANIFEST, SAFE_DIR / "release_manifest.json"):
        if candidate.exists():
            return json.loads(candidate.read_text(encoding="utf-8"))
    raw = git("show", "main:tools/release_manifest.json")
    return json.loads(raw)


def install_safe_copy() -> None:
    """把回退工具与清单副本放进 .git/xg_rollback，避免在旧版本工作区找不到脚本。"""
    import shutil

    SAFE_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy2(Path(__file__).resolve(), SAFE_DIR / "rollback.py")
    if MANIFEST.exists():
        shutil.copy2(MANIFEST, SAFE_DIR / "release_manifest.json")


def delivery_root(m: dict) -> Path:
    return Path(m["delivery_root"])


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def find_entry(m: dict, arg: str) -> dict | None:
    key = arg.lstrip("vV")
    for e in m["versions"]:
        if e["version"] == key:
            return e
    return None


def pubspec_version() -> str | None:
    if not PUBSPEC.exists():
        return None
    m = re.search(r"^version:\s*(\S+)", PUBSPEC.read_text(encoding="utf-8"), re.M)
    return m.group(1) if m else None


def verify_entry(m: dict, e: dict) -> tuple[bool, list[str]]:
    root = delivery_root(m)
    ver = e["version"]
    lines: list[str] = []
    ok = True

    commit = e.get("commit")
    tag = e.get("tag")
    if not commit:
        ok = False
        lines.append(f"[✗] 源码：无对应 Git 提交（{e.get('note') or '未知'}）")
    else:
        r = subprocess.run(
            ["git", "cat-file", "-e", f"{commit}^{{commit}}"],
            cwd=REPO,
            capture_output=True,
        )
        if r.returncode != 0:
            ok = False
            lines.append(f"[✗] 源码：commit {commit} 不存在")
        else:
            tag_commit = git("rev-parse", tag, check=False) if tag else ""
            if tag and tag_commit != commit:
                ok = False
                lines.append(f"[✗] 标签：{tag} 指向 {tag_commit[:8]}，与清单 {commit[:8]} 不符")
            else:
                subject = git("log", "-1", "--format=%s", commit)
                lines.append(f"[✓] 源码：{tag or '(无标签)'} → {commit[:8]} {subject}")

    for key, label in (("arm64", "arm64 主推包"), ("universal", "通用包")):
        rel = e.get(f"apk_{key}")
        expected = e.get(f"sha256_{key}")
        if not rel:
            continue
        p = root / rel
        if not p.is_file():
            ok = False
            lines.append(f"[✗] {label}：文件缺失 {p}")
            continue
        actual = sha256_of(p)
        if expected and actual != expected:
            ok = False
            lines.append(f"[✗] {label}：SHA256 不匹配（期望 {expected[:12]}，实际 {actual[:12]}）")
        else:
            lines.append(f"[✓] {label}：{rel} · {p.stat().st_size / 1048576:.2f} MB · SHA256 {actual[:12]}…")

    for rel in e.get("docs", []):
        p = root / rel
        if p.is_file():
            lines.append(f"[✓] 说明：{rel}")
        else:
            lines.append(f"[!] 说明：文件缺失 {rel}（不影响源码与 APK 回退）")

    expected_pub = e.get("pubspec_version")
    if commit and expected_pub:
        actual_pub = git("show", f"{commit}:pubspec.yaml").splitlines()
        found = next(
            (ln.split(":", 1)[1].strip() for ln in actual_pub if ln.startswith("version:")),
            None,
        )
        if found != expected_pub:
            ok = False
            lines.append(f"[✗] 版本号：{commit[:8]} 的 pubspec 为 {found}，清单期望 {expected_pub}")
        else:
            lines.append(f"[✓] 版本号：{expected_pub}")

    return ok, lines


def cmd_list(m: dict) -> None:
    print(f"交付根目录：{delivery_root(m)}")
    print(f"仓库：{m['repo']}  ·  最新版本：v{m['latest_version']}\n")
    print(f"{'版本':<10} {'标签':<10} {'提交':<10} {'arm64':<7} {'通用':<7} {'说明'}")
    print("-" * 66)
    for e in reversed(m["versions"]):
        ver = e["version"]
        commit = (e.get("commit") or "—")[:8]
        a64 = "✓" if e.get("apk_arm64") and (delivery_root(m) / e["apk_arm64"]).is_file() else "✗"
        uni = "✓" if e.get("apk_universal") and (delivery_root(m) / e["apk_universal"]).is_file() else "✗"
        docs = str(len(e.get("docs", [])))
        print(f"{ver:<10} {(e.get('tag') or '—'):<10} {commit:<10} {a64:<7} {uni:<7} {docs}")
    print("\n回退：python tools/rollback.py checkout <版本号>；还原：python .git/xg_rollback/rollback.py restore 或 git checkout main")


def cmd_verify(m: dict, arg: str) -> int:
    e = find_entry(m, arg)
    if not e:
        print(f"未找到版本 {arg}。可用版本：{', '.join(x['version'] for x in m['versions'])}")
        return 2
    ok, lines = verify_entry(m, e)
    print(f"=== v{e['version']} 校验 {'通过' if ok else '失败'} ===")
    for ln in lines:
        print(" ", ln)
    return 0 if ok else 1


def cmd_plan(m: dict, arg: str) -> int:
    e = find_entry(m, arg)
    if not e:
        print(f"未找到版本 {arg}。")
        return 2
    ok, lines = verify_entry(m, e)
    print(f"=== v{e['version']} 回退计划（未执行）===")
    for ln in lines:
        print(" ", ln)
    print("\n将执行：")
    if not e.get("commit"):
        print("  [!] 无源码提交，只能定位安装包，无法 checkout 源码")
    else:
        print(f"  1. git checkout -B rollback/v{e['version']} {e['commit']}")
        print(f"  2. 校验 pubspec.yaml == {e.get('pubspec_version')}")
        print("  3. 打印对应 APK 绝对路径与 SHA256（不覆盖桌面任何文件）")
        print(f"  4. 还原：python .git/xg_rollback/rollback.py restore 或 git checkout main（不丢提交）")
    return 0 if ok else 1


def cmd_checkout(m: dict, arg: str) -> int:
    e = find_entry(m, arg)
    if not e:
        print(f"未找到版本 {arg}。")
        return 2
    ok, lines = verify_entry(m, e)
    if not ok:
        print(f"v{e['version']} 校验未通过，拒绝回退：")
        for ln in lines:
            print(" ", ln)
        return 1
    if git("status", "--porcelain"):
        print("当前工作区有未提交改动，拒绝回退以免覆盖。请先提交或 stash 后重试。")
        return 1

    previous = git("rev-parse", "--abbrev-ref", "HEAD")
    branch = f"rollback/v{e['version']}"
    commit = e["commit"]
    # 必须在切分支前安装副本：旧版本工作区里没有本脚本。
    install_safe_copy()
    git("checkout", "-B", branch, commit)
    actual_pub = pubspec_version()
    if e.get("pubspec_version") and actual_pub != e["pubspec_version"]:
        git("checkout", previous)
        print(f"回退后 pubspec 版本 {actual_pub} 与清单 {e['pubspec_version']} 不符，已自动还原到 {previous}。")
        return 1

    root = delivery_root(m)
    print(f"\n已精确回退到 v{e['version']}（分支 {branch}，commit {commit[:8]}，pubspec {actual_pub}）。")
    print("main 分支未改动；执行 python .git/xg_rollback/rollback.py restore 或 git checkout main 可随时回到最新版。")
    print("\n对应安装包（请手动安装，工具不会覆盖桌面文件）：")
    for key, label in (("arm64", "arm64 主推包"), ("universal", "通用包")):
        rel = e.get(f"apk_{key}")
        if rel:
            print(f"  {label}：{(root / rel)}")
            print(f"    SHA256：{e.get(f'sha256_{key}')}")
    return 0


def cmd_restore(m: dict) -> int:
    git("checkout", "main")
    print(f"已回到 main 最新版，pubspec 版本：{pubspec_version()}，HEAD：{git('rev-parse', '--short', 'HEAD')}")
    return 0


def cmd_check(m: dict) -> int:
    print("=== 发布收口检查 ===")
    ok = True
    dirty = git("status", "--porcelain")
    if dirty:
        ok = False
        print("[✗] 工作区有未提交改动：")
        print(dirty)
    else:
        print("[✓] 工作区干净")

    head = git("rev-parse", "HEAD")
    tags = [t for t in git("tag", "--points-at", head).splitlines() if t]
    if tags:
        print(f"[✓] 当前 HEAD 已打标签：{', '.join(tags)}")
    else:
        latest_commit = m["versions"][-1].get("commit")
        if latest_commit and subprocess.run(
            ["git", "merge-base", "--is-ancestor", latest_commit, "HEAD"],
            cwd=REPO,
            capture_output=True,
        ).returncode == 0:
            print(
                f"[✓] 当前 HEAD 位于最新发布 v{m['latest_version']} ({latest_commit[:8]}) 之后"
                "（多为工具/文档提交），源码基线正确"
            )
        else:
            ok = False
            print("[✗] 当前 HEAD 不在最新发布标签的提交链上，且 HEAD 未打标签")

    latest = m["versions"][-1]
    pv = pubspec_version()
    if pv == latest.get("pubspec_version"):
        print(f"[✓] pubspec 版本与清单最新条目一致：{pv}")
    else:
        ok = False
        print(f"[✗] pubspec 版本 {pv} 与清单最新条目 {latest.get('pubspec_version')} 不一致")

    eok, lines = verify_entry(m, latest)
    for ln in lines:
        print(" ", ln)
    if not eok:
        ok = False
    print(f"\n结论：{'PASS 发布收口完整' if ok else 'FAIL 请先补齐提交/标签/台账/包校验'}")
    return 0 if ok else 1


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    cmd = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else None
    m = load_manifest()
    handlers = {
        "list": lambda: cmd_list(m) or 0,
        "verify": lambda: cmd_verify(m, arg) if arg else 2,
        "plan": lambda: cmd_plan(m, arg) if arg else 2,
        "checkout": lambda: cmd_checkout(m, arg) if arg else 2,
        "restore": lambda: cmd_restore(m),
        "check": lambda: cmd_check(m),
    }
    if cmd not in handlers:
        print(f"未知命令：{cmd}\n{__doc__}")
        return 2
    return handlers[cmd]()


if __name__ == "__main__":
    raise SystemExit(main())
