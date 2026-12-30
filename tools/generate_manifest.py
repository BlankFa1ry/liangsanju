#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成/刷新机器可读版本清单 tools/release_manifest.json。

以磁盘上真实存在的 APK 与 Git 标签为事实源，自动计算 SHA256，
避免手工抄录版本号或哈希造成回退错位。

用法：python tools/generate_manifest.py
"""

from __future__ import annotations

import hashlib
import json
import re
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DELIVERY = Path("C:/Users/LXD10/Desktop/心光APP")
RELEASES = DELIVERY / "releases"
DOCS = DELIVERY / "docs"
OUT = REPO / "tools" / "release_manifest.json"

APK_RE = re.compile(r"^xinguang-v(\d+\.\d+\.\d+)(?:-(arm64))?\.apk$")
DOC_RE = re.compile(r"V(\d+\.\d+\.\d+)")

# 早期文档标题用 V3.4 / V3.8 等短写法，显式补齐版本号映射。
DOC_VERSION_OVERRIDE = {
    "02-开发交付与自测指南-V1.md": "1.0.0",
    "03-V2迭代规格与交付说明.md": "2.0.0",
    "04-V2.1缺陷修复与迭代说明.md": "2.1.0",
    "05-V3情绪引擎与交互重构说明.md": "3.0.0",
    "06-V3.1缺陷修复与PC回归说明.md": "3.1.0",
    "08-V3.2功能迭代规格与路线.md": "3.2.0",
    "10-V3.3体验打磨与动效规范.md": "3.3.0",
    "13-V3.4桌面独立随机与笔记心语及情绪成长路线.md": "3.4.0",
    "14-V3.5读懂自己与人机交互审视.md": "3.5.0",
    "15-V3.6悬浮按钮避让与引擎核查及会照顾自己.md": "3.6.0",
    "16-V3.7交互减负与V4大更新规划.md": "3.7.0",
    "17-心光APP全功能与情绪引擎小白说明书.md": "3.7.0",
    "18-V3.8本地情绪引擎专业化升级与心理学评测.md": "3.8.0",
}

# 已由 aapt 实测校验过的 versionCode；其余留空，避免猜测。
VERIFIED_VERSION_CODES = {
    "3.8.4": (2020, 20),
    "3.8.3": (2019, 19),
    "3.8.2": (2018, 18),
    "3.8.1": (2017, 17),
    "3.8.0": (2016, 16),
    "3.7.0": (2015, 15),
    "3.6.0": (2014, 14),
    "3.5.0": (2013, 13),
    "3.4.0": (2012, 12),
    "3.3.2": (2011, 11),
    "3.3.1": (10, 10),
}

# 无对应 Git 提交的历史版本（仓库自 V2.0.0 起）。
NO_COMMIT_VERSIONS = {"1.0.0"}


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(
        ["git", *args], cwd=REPO, text=True, encoding="utf-8"
    ).strip()


def main() -> None:
    tags: dict[str, str] = {}
    for line in git("show-ref", "--tags").splitlines():
        commit, ref = line.split(None, 1)
        if ref.startswith("refs/tags/v"):
            tags[ref.removeprefix("refs/tags/v")] = commit

    docs_by_version: dict[str, list[str]] = {}
    if DOCS.is_dir():
        for p in sorted(DOCS.glob("*.md")):
            ver = DOC_VERSION_OVERRIDE.get(p.name)
            if not ver:
                m = DOC_RE.search(p.name)
                if not m:
                    m = DOC_RE.search("\n".join(p.read_text(encoding="utf-8").splitlines()[:20]))
                ver = m.group(1) if m else None
            if ver:
                docs_by_version.setdefault(ver, []).append(f"docs/{p.name}")

    by_version: dict[str, dict] = {}
    for p in sorted(RELEASES.glob("*.apk")):
        m = APK_RE.match(p.name)
        if not m:
            continue
        ver, abi = m.group(1), m.group(2)
        entry = by_version.setdefault(
            ver,
            {
                "version": ver,
                "tag": f"v{ver}" if ver in tags else None,
                "commit": tags.get(ver),
                "pubspec_version": None,
                "version_code_arm64": None,
                "version_code_universal": None,
                "apk_arm64": None,
                "sha256_arm64": None,
                "size_arm64": None,
                "apk_universal": None,
                "sha256_universal": None,
                "size_universal": None,
                "docs": docs_by_version.get(ver, []),
                "note": None,
            },
        )
        key = "arm64" if abi else "universal"
        entry[f"apk_{key}"] = f"releases/{p.name}"
        entry[f"sha256_{key}"] = sha256_of(p)
        entry[f"size_{key}"] = p.stat().st_size

    ordered = sorted(by_version.values(), key=lambda e: tuple(
        int(x) for x in e["version"].split(".")
    ))
    for e in ordered:
        ver = e["version"]
        if ver in VERIFIED_VERSION_CODES:
            a64, uni = VERIFIED_VERSION_CODES[ver]
            if e["apk_arm64"]:
                e["version_code_arm64"] = a64
            if e["apk_universal"]:
                e["version_code_universal"] = uni
        if ver in NO_COMMIT_VERSIONS:
            e["note"] = "仓库历史自 V2.0.0 起始，本版无对应源码提交"
        if not e["commit"]:
            e["tag"] = None
        # pubspec_version 与 versionCode 对应；无实测时留空，不臆测。
        if e["version_code_universal"] is not None:
            e["pubspec_version"] = f"{ver}+{e['version_code_universal']}"
        elif ver in NO_COMMIT_VERSIONS:
            e["pubspec_version"] = None

    manifest = {
        "schema_version": 1,
        "repo": str(REPO).replace("\\", "/"),
        "delivery_root": str(DELIVERY).replace("\\", "/"),
        "latest_version": ordered[-1]["version"] if ordered else None,
        "versions": ordered,
    }
    OUT.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f"已生成 {OUT.relative_to(REPO).as_posix()}："
        f"{len(ordered)} 个版本，{len(tags)} 个 Git 标签"
    )


if __name__ == "__main__":
    main()
