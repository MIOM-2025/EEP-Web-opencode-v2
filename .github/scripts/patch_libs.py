#!/usr/bin/env python3
"""构建前给第三方库打 HTML5 补丁。

为什么需要：lime/flixel 在 html5 目标下有几处空指针/上下文问题，
以及 lime 的 ApplicationMain 模板会把游戏主类当成 lime.app.Application 使用
（报 Main has no field meta/createWindow/preloader）。
这些补丁来自同项目已验证可跑的构建。

用法：python3 .github/scripts/patch_libs.py
"""
import glob
import os
import shutil
import subprocess
import sys


def haxelib_path(name):
    try:
        out = subprocess.run(['haxelib', 'path', name], capture_output=True, text=True, timeout=60)
        for line in out.stdout.split('\n'):
            line = line.strip()
            if line and os.path.isdir(line):
                return line
    except Exception:
        pass
    return None


def patch_file(path, pairs, label):
    if not os.path.exists(path):
        print('  [skip] 不存在: %s' % path)
        return False
    s = open(path, encoding='utf-8', errors='replace').read()
    orig = s
    for old, new in pairs:
        if old not in s:
            print('  [warn] %s: 未匹配 %s' % (label, old[:50].replace(chr(10), ' ')))
            continue
        s = s.replace(old, new)
    if s != orig:
        open(path, 'w', encoding='utf-8').write(s)
        print('  [patched] %s' % label)
        return True
    print('  [ok] 无需改动: %s' % label)
    return False


def patch_by_glob(pattern, pairs, label):
    paths = glob.glob(pattern)
    if not paths:
        print('  [skip] 找不到: %s' % pattern)
        return False
    return patch_file(paths[0], pairs, label)


def main():
    n = 0
    print('patching libraries for HTML5...')

    # 1) lime HTML5Application：dispatch(Float) 而签名要 Int
    n += patch_file(
        '.haxelib/lime/git/src/lime/_internal/backend/html5/HTML5Application.hx',
        [('parent.onUpdate.dispatch(deltaTime);',
          'parent.onUpdate.dispatch(Std.int(deltaTime));')],
        'lime HTML5Application.hx: onUpdate.dispatch 传 Int')

    # 2) flixel FlxG：stage.window.context 可能为 null
    n += patch_by_glob(
        '.haxelib/flixel/git/flixel/FlxG.hx',
        [(
            '\t\trenderMethod = switch (stage.window.context.type)\n'
            '\t\t{\n'
            '\t\t\tcase OPENGL, OPENGLES, WEBGL: DRAW_TILES;\n'
            '\t\t\tdefault: BLITTING;\n'
            '\t\t}',
            '\t\tvar __ctx = stage.window.context;\n'
            '\t\tif (__ctx != null)\n'
            '\t\t{\n'
            '\t\t\trenderMethod = switch (__ctx.type)\n'
            '\t\t\t{\n'
            '\t\t\t\tcase OPENGL, OPENGLES, WEBGL: DRAW_TILES;\n'
            '\t\t\t\tdefault: BLITTING;\n'
            '\t\t\t}\n'
            '\t\t}'
        )],
        'flixel FlxG.hx: null render context')

    # 3) lime HTML5Window：WebGL context 创建失败时多参数回退
    n += patch_file(
        '.haxelib/lime/git/src/lime/_internal/backend/html5/HTML5Window.hx',
        [(
            'webgl = cast canvas.getContext(name, options);',
            'webgl = cast canvas.getContext(name, options);\n'
            '\t\t\t\tif (webgl == null) webgl = cast canvas.getContext(name);\n'
            '\t\t\t\tif (webgl == null) webgl = cast canvas.getContext(name, { alpha: true, depth: false, stencil: true, antialias: false, premultipliedAlpha: true, preserveDrawingBuffer: false });'
        )],
        'lime HTML5Window.hx: WebGL context 回退')

    # 4) flixel FlxSprite：_frame 为 null 时 draw 崩
    n += patch_by_glob(
        '.haxelib/flixel/git/flixel/FlxSprite.hx',
        [
            ('if (isFrameNull)', 'if (isFrameNull || _frame == null)'),
            ('if (alpha == 0 || _frame.type == FlxFrameType.EMPTY)',
             'if (alpha == 0 || _frame == null || _frame.type == FlxFrameType.EMPTY)'),
        ],
        'flixel FlxSprite.hx: null frame in draw')

    # 5) 用 openfl 版的 ApplicationMain 模板替换 lime 的。
    #    lime 的模板 new ::APP_MAIN::() 并把游戏主类当 lime.app.Application 用
    #    （报 Main has no field meta/createWindow/preloader）；
    #    openfl 的模板正确 new openfl.display.Application()，并让主类作为显示对象。
    src = 'templates/haxe/ApplicationMain.hx'
    lime = haxelib_path('lime')
    if lime and os.path.exists(src):
        dst = os.path.join(lime, 'templates', 'haxe', 'ApplicationMain.hx')
        if os.path.exists(dst):
            shutil.copyfile(src, dst)
            print('  [patched] lime templates/haxe/ApplicationMain.hx <- 项目的 openfl 版')
            n += 1
        else:
            print('  [warn] lime 模板不存在: %s' % dst)
    else:
        print('  [skip] 找不到 lime 路径或项目模板（lime=%s）' % lime)

    print('done, %d patch(es) applied' % n)
    return 0


if __name__ == '__main__':
    sys.exit(main())
