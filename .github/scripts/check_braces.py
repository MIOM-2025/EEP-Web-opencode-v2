#!/usr/bin/env python3
"""模拟 web 预处理（裁掉 #if !web 块），检查每个文件的括号是否平衡。

这类问题很隐蔽：条件编译把某个 { 连同它的 } 部分裁掉后，
剩下的代码括号不配对，Haxe 会报 "Expected }" 但不指出真正原因。
用法：python3 .github/scripts/check_braces.py source [更多目录...]
"""
import os
import re
import sys


def brace_delta(txt):
    s = re.sub(r'//[^\n]*', '', txt)
    s = re.sub(r'"(\\.|[^"\\])*"', '""', s)
    s = re.sub(r"'(\\.|[^'\\])*'", "''", s)
    return s.count('{'), s.count('}')


def simulate_web(lines):
    """返回裁剪后的行（保留原始行号方便定位）。"""
    stack = []
    out = []
    for i, l in enumerate(lines, 1):
        t = l.strip()
        if t.startswith('#if'):
            stack.append(not (t[3:].strip() == '!web'))
            out.append('')
            continue
        if t.startswith('#elseif'):
            if stack:
                stack[-1] = False
            out.append('')
            continue
        if t.startswith('#else'):
            if stack:
                stack[-1] = not stack[-1]
            out.append('')
            continue
        if t.startswith('#end'):
            if stack:
                stack.pop()
            out.append('')
            continue
        out.append(l if all(stack) else '')
    return out


def main():
    dirs = sys.argv[1:] or ['source']
    bad = 0
    checked = 0
    for d in dirs:
        for dp, dn, fn in os.walk(d):
            for f in fn:
                if not f.endswith('.hx'):
                    continue
                p = os.path.join(dp, f)
                lines = open(p, encoding='utf-8', errors='replace').read().split(chr(10))
                if not any('#if' in l for l in lines):
                    continue
                checked += 1
                clean = simulate_web(lines)
                depth = 0
                for i, l in enumerate(clean, 1):
                    o, c = brace_delta(l)
                    depth += o - c
                if depth != 0:
                    bad += 1
                    print('[不平衡] %s  深度=%+d' % (p, depth))
                    # 再找出第一个多余 } 的位置
                    merged = chr(10).join(clean)
                    merged = re.sub(r'//[^\n]*', '', merged)
                    merged = re.sub(r'"(\\.|[^"\\])*"', '""', merged)
                    merged = re.sub(r"'(\\.|[^'\\])*'", "''", merged)
                    dd = 0
                    for k, ch in enumerate(merged):
                        if ch == '{':
                            dd += 1
                        elif ch == '}':
                            dd -= 1
                            if dd < 0:
                                print('          第一个多余 } 约在原始行 %d' % (merged[:k].count(chr(10)) + 1))
                                break
    print('检查了 %d 个含条件编译的文件，发现 %d 个括号不平衡' % (checked, bad))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
