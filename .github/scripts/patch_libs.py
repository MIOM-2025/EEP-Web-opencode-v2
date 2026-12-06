#!/usr/bin/env python3
"""构建前给第三方库打 HTML5 补丁（含模板替换）。

依赖是用 haxelib 装的（可能装在全局路径而不是 .haxelib/），
所以统一用 `haxelib path <name>` 定位，不硬编码目录。
"""
import os
import shutil
import subprocess
import sys


def haxelib_root(name):
    try:
        out = subprocess.run(["haxelib", "path", name], capture_output=True, text=True, timeout=60)
        for line in out.stdout.split(chr(10)):
            line = line.strip()
            if line and os.path.isdir(line):
                p = line.rstrip("/")
                if p.endswith("/src"):
                    p = p[:-4]
                return p
    except Exception as e:
        print("  [warn] haxelib path %s failed: %s" % (name, e))
    return None


def patch_file(path, pairs, label):
    if not path or not os.path.exists(path):
        print("  [skip] missing: %s" % path)
        return False
    s = open(path, encoding="utf-8", errors="replace").read()
    orig = s
    for old, new in pairs:
        if old not in s:
            print("  [warn] %s: no match %s" % (label, old[:50].replace(chr(10), " ")))
            continue
        s = s.replace(old, new)
    if s != orig:
        open(path, "w", encoding="utf-8").write(s)
        print("  [patched] %s" % label)
        return True
    print("  [ok] no change: %s" % label)
    return False


def main():
    n = 0
    print("patching libraries for HTML5...")
    lime = haxelib_root("lime")
    flixel = haxelib_root("flixel")
    print("  lime   = %s" % lime)
    print("  flixel = %s" % flixel)

    if lime:
        n += patch_file(
            os.path.join(lime, "src/lime/_internal/backend/html5/HTML5Application.hx"),
            [("parent.onUpdate.dispatch(deltaTime);",
              "parent.onUpdate.dispatch(Std.int(deltaTime));")],
            "lime HTML5Application.hx onUpdate.dispatch Int")
        n += patch_file(
            os.path.join(lime, "src/lime/_internal/backend/html5/HTML5Window.hx"),
            [("webgl = cast canvas.getContext(name, options);",
              "webgl = cast canvas.getContext(name, options);" + chr(10) +
              chr(9)*4 + "if (webgl == null) webgl = cast canvas.getContext(name);" + chr(10) +
              chr(9)*4 + "if (webgl == null) webgl = cast canvas.getContext(name, { alpha: true, depth: false, stencil: true, antialias: false, premultipliedAlpha: true, preserveDrawingBuffer: false });")],
            "lime HTML5Window.hx WebGL context fallback")
        src = "templates/haxe/ApplicationMain.hx"
        dst = os.path.join(lime, "templates/haxe/ApplicationMain.hx")
        if os.path.exists(src):
            if os.path.exists(dst):
                if open(src, encoding="utf-8").read() != open(dst, encoding="utf-8").read():
                    shutil.copyfile(src, dst)
                    print("  [patched] lime ApplicationMain.hx <- openfl version")
                    n += 1
                else:
                    print("  [ok] lime ApplicationMain.hx already openfl version")
            else:
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copyfile(src, dst)
                print("  [patched] wrote lime ApplicationMain.hx")
                n += 1

    if flixel:
        old_rm = chr(9)*2 + "renderMethod = switch (stage.window.context.type)" + chr(10) + chr(9)*2 + "{" + chr(10) + chr(9)*3 + "case OPENGL, OPENGLES, WEBGL: DRAW_TILES;" + chr(10) + chr(9)*3 + "default: BLITTING;" + chr(10) + chr(9)*2 + "}"
        new_rm = (chr(9)*2 + "var __ctx = stage.window.context;" + chr(10) +
                  chr(9)*2 + "if (__ctx != null)" + chr(10) +
                  chr(9)*2 + "{" + chr(10) +
                  chr(9)*3 + "renderMethod = switch (__ctx.type)" + chr(10) +
                  chr(9)*3 + "{" + chr(10) +
                  chr(9)*4 + "case OPENGL, OPENGLES, WEBGL: DRAW_TILES;" + chr(10) +
                  chr(9)*4 + "default: BLITTING;" + chr(10) +
                  chr(9)*3 + "}" + chr(10) +
                  chr(9)*2 + "}")
        n += patch_file(os.path.join(flixel, "flixel/FlxG.hx"), [(old_rm, new_rm)], "flixel FlxG.hx null render context")
        n += patch_file(
            os.path.join(flixel, "flixel/FlxSprite.hx"),
            [("if (isFrameNull)", "if (isFrameNull || _frame == null)"),
             ("if (alpha == 0 || _frame.type == FlxFrameType.EMPTY)",
              "if (alpha == 0 || _frame == null || _frame.type == FlxFrameType.EMPTY)")],
            "flixel FlxSprite.hx null frame in draw")

    print("done, %d patch(es) applied" % n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
