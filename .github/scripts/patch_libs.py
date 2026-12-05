"""构建前给第三方库打 HTML5 补丁。

为什么需要：lime/flixel 的某些文件在 html5 目标下引用了只在原生平台存在的类型，
而我们不能改库源码（每次 CI 都会重新 clone）。所以在构建前就地打补丁。

用法：python3 .github/scripts/patch_libs.py
"""
import os
import sys

HAXELIB = '.haxelib'

def patch_file(path, old, new, label):
    if not os.path.exists(path):
        print('  [skip] 不存在: %s' % path)
        return False
    s = open(path, encoding='utf-8', errors='replace').read()
    if new.split(chr(10))[0] in s and old not in s:
        print('  [ok] 已打过补丁: %s' % label)
        return False
    if old not in s:
        print('  [warn] 未匹配: %s' % label)
        return False
    s = s.replace(old, new, 1)
    open(path, 'w', encoding='utf-8').write(s)
    print('  [patched] %s' % label)
    return True

def main():
    n = 0
    print('patching libraries for HTML5...')

    # 1) flixel FlxSoundData：AudioDecoder 只有原生平台有，使用处本来就包在 #if native 里
    for f in ['.haxelib/flixel/git/flixel/sound/FlxSoundData.hx']:
        n += patch_file(
            f,
            'import lime.media.AudioDecoder;',
            '#if native' + chr(10) + 'import lime.media.AudioDecoder;' + chr(10) + '#end',
            'flixel/sound/FlxSoundData.hx: AudioDecoder import')

    print('done, %d patch(es) applied' % n)
    return 0

if __name__ == '__main__':
    sys.exit(main())
