#!/usr/bin/env python3
"""扫描构建产物目录，生成 asset-ids.js（window.__CNE_ASSETS）。

背景：项目的 openfl/utils/Assets.hx 重写了 exists()/getBitmapData()，
让它先查 window.__CNE_FS_url（页面里的"内存磁盘"）。清单来自本脚本。

关键点：清单必须包含【所有】资源路径，而不只是图片。
  - 图片/字体/文本：页面会真的拉成 blob 放进映射表（同步取图需要它）；
  - 音频/视频：只登记路径（用于 exists() 返回 true），页面【不】为它们建 blob，
    因为给上千个音视频建 blob 会拖死首次启动。
缺少音频路径会导致 Assets.exists(声音) 一直 false，游戏疯狂重试创建音频对象，
把 Howler 的 HTML5 音频池撑爆（日志刷 "HTML5 Audio pool exhausted"）并卡死。

用法：python3 .github/scripts/gen_asset_ids.py export/release/html5/bin
"""
import json
import os
import sys
from urllib.parse import quote

# 会真正取成 blob 的（同步 API 要用）
BLOB_EXT = (".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp",
            ".ttf", ".otf", ".woff", ".woff2",
            ".txt", ".json", ".xml", ".hx", ".frag", ".vert", ".md", ".csv")

# 只登记路径、不建 blob 的（异步加载，存在性检查需要）
INDEX_EXT = (".ogg", ".mp3", ".wav", ".m4a", ".aac", ".flac",
             ".mp4", ".webm", ".mkv", ".mov")

SKIP_DIRS = {".git", "manifest", "docs"}
SKIP_FILES = {"index.html", "asset-ids.js", "favicon.ico"}


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "export/release/html5/bin"
    if not os.path.isdir(root):
        print("找不到目录 %s" % root)
        return 1
    entries = []
    for dp, dns, fns in os.walk(root):
        rel_dir = os.path.relpath(dp, root)
        parts = [] if rel_dir == "." else rel_dir.split(os.sep)
        if any(p in SKIP_DIRS for p in parts):
            continue
        for fn in fns:
            if fn in SKIP_FILES or fn.endswith(".js") or fn.endswith(".map"):
                continue
            ext = os.path.splitext(fn)[1].lower()
            if ext in BLOB_EXT:
                kind = "blob"
            elif ext in INDEX_EXT:
                kind = "index"
            else:
                continue
            rel = os.path.join(*parts, fn) if parts else fn
            entries.append((quote(rel, safe=""), kind))
    entries = sorted(set(entries))
    blobs = sum(1 for _, k in entries if k == "blob")
    idxs = sum(1 for _, k in entries if k == "index")
    print("扫描 %s -> %d 条（需要建 blob 的 %d，只登记路径的 %d）" % (root, len(entries), blobs, idxs))
    out = os.path.join(root, "asset-ids.js")
    body = ",\n".join('{"id":%s,"t":%s}' % (json.dumps(i), json.dumps(k)) for i, k in entries)
    with open(out, "w", encoding="utf-8") as fh:
        fh.write("window.__CNE_ASSETS=[\n" + body + "\n];\n")
    print("已写出 %s（%d 字节）" % (out, os.path.getsize(out)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
