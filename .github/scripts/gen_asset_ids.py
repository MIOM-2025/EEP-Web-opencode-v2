#!/usr/bin/env python3
"""扫描构建产物目录，生成 asset-ids.js（window.__CNE_ASSETS）。

为什么需要：项目的 openfl/utils/Assets.hx 重写了 exists()/getBitmapData()，
让它先查 window.__CNE_FS_url（页面里的"内存磁盘"）。那张表由 asset-ids.js
提供的 window.__CNE_ASSETS 预热出来。清单为空时，Assets.exists() 会退回
lime（要求 id 带 "default:" 前缀），全部返回 false，flixel 找不到贴图，
每帧重试兜底图，画面就是空白（只剩光标）。

不用解析 manifest：AMF 序列化里有引用机制（R3R6R5…），逐条抓字段不可靠。
直接按"资源 id 就是文件路径（URL 编码）"这条约定扫描产物目录即可。

用法：python3 .github/scripts/gen_asset_ids.py export/release/html5/bin
"""
import json
import os
import sys
from urllib.parse import quote

# 需要预热的扩展名（图片/字体/文本/着色器）。音视频不预热：
# 给上千个音视频建 blob 会拖死首次启动，它们本来就是按需加载的。
PRELOAD_EXT = (".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp",
               ".ttf", ".otf", ".woff", ".woff2",
               ".txt", ".json", ".xml", ".hx", ".frag", ".vert", ".md", ".csv")

# 这些是构建/工具产物，不是游戏资源
SKIP_DIRS = {".git", "manifest", "docs"}
SKIP_FILES = {"index.html", "asset-ids.js", "diagnose.html", "diagnose2.html",
              "diag3.html", "diag4.html", "diag5.html", "diag6.html",
              "t-immediate.html", "t-loadonly.html", "favicon.ico"}


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "export/release/html5/bin"
    if not os.path.isdir(root):
        print("找不到目录 %s" % root)
        return 1
    ids = []
    for dp, dns, fns in os.walk(root):
        rel_dir = os.path.relpath(dp, root)
        parts = [] if rel_dir == "." else rel_dir.split(os.sep)
        if any(p in SKIP_DIRS for p in parts):
            continue
        for fn in fns:
            if fn in SKIP_FILES:
                continue
            if fn.endswith(".js") or fn.endswith(".map"):
                continue
            ext = os.path.splitext(fn)[1].lower()
            if ext not in PRELOAD_EXT:
                continue
            rel = os.path.join(*parts, fn) if parts else fn
            if not rel.startswith("assets/") and not rel.startswith("mods/") \
               and not rel.startswith("flixel/") and not rel.startswith("flxanimate/") \
               and not rel.startswith("modchart/"):
                # 其它顶层目录也保留（engine 之类）
                pass
            ids.append(quote(rel, safe=""))
    ids = sorted(set(ids))
    print("扫描 %s -> %d 个资源 id" % (root, len(ids)))
    from collections import Counter
    c = Counter(os.path.splitext(i)[1].lower() for i in ids)
    print("  按类型:", dict(c.most_common(10)))
    out = os.path.join(root, "asset-ids.js")
    body = ",\n".join('{"id":%s,"t":""}' % json.dumps(i) for i in ids)
    with open(out, "w", encoding="utf-8") as fh:
        fh.write("window.__CNE_ASSETS=[\n" + body + "\n];\n")
    print("已写出 %s（%d 字节）" % (out, os.path.getsize(out)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
