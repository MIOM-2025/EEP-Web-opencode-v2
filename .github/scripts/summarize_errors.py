#!/usr/bin/env python3
"""汇总 all-errors.log：区分「真错误」和「文件被临时移走导致的连锁错误」。

收集阶段会把报错文件临时改名后再编译，所以后续轮次会出现一堆
"Type not found : <被移走的类>" —— 那些不是真错误，这里过滤掉。
"""
import re
import sys

path = sys.argv[1] if len(sys.argv) > 1 else 'all-errors.log'
try:
    t = open(path, encoding='utf-8', errors='replace').read()
except OSError as e:
    print('读不到 %s: %s' % (path, e))
    raise SystemExit(0)

t = re.sub(r'\x1b\[[0-9;]*m', '', t)

moved = set(re.findall(r'第 \d+ 轮报错文件: (\S+)', t))
moved_names = {m.split('/')[-1][:-3] for m in moved}

blocks = re.split(r'(?=ERROR  )', t)
real, chain = [], []
for b in blocks:
    if not b.startswith('ERROR'):
        continue
    head = b.split(chr(10))[0].strip()
    tn = re.search(r'Type not found : (\S+)', b)
    if tn and tn.group(1).split('.')[-1] in moved_names:
        chain.append(head)
        continue
    detail = ''
    lines = [l for l in b.split(chr(10))[1:] if l.strip()]
    if len(lines) >= 3:
        detail = lines[2].strip()
    real.append(head + ('   ||   ' + detail if detail else ''))

print('===== 真错误 %d 条 =====' % len(real))
for r in real:
    print('  ' + r[:160])
print()
print('===== 连锁错误 %d 条（忽略）=====' % len(chain))
for c in chain[:5]:
    print('  ' + c[:120])
