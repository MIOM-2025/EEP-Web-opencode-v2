#!/usr/bin/env python3
"""Add the on-screen pad and a cache-busting stamp to the built index.html."""
import os
import re

PAD = '.github/scripts/touch-controls.html'
TARGET = os.environ.get('CNE_INDEX', 'export/release/html5/bin/index.html')
NEWLINE = chr(10)

pad = open(PAD, encoding='utf-8').read()
html = open(TARGET, encoding='utf-8').read()

if 'cne-pad' in html:
    start = html.index('<div id="cne-pad">')
    end = html.index('</script>', start) + len('</script>')
    html = html[:start] + pad + html[end:]
elif '</body>' in html:
    html = html.replace('</body>', pad + NEWLINE + '</body>', 1)
else:
    html = html + NEWLINE + pad

GATE = """<script>
(function () {
  if (window.__cneGateInstalled) return;
  window.__cneGateInstalled = true;

  // every asset is pulled into an in-memory disk once; the engine then loads
  // from these blob urls (or the warmed browser cache) instead of the network
  window.__CNE_FS_MAP = window.__CNE_FS_MAP || {};   // 路径 -> blob URL（图片/字体/文本）
  // 所有已知资源路径（含音频/视频）。这些只用于 exists() 判定，不建 blob：
  // 给上千个音视频建 blob 会把首次启动拖死。
  window.__CNE_ALL = window.__CNE_ALL || {};
  window.__CNE_FS_TEXT = window.__CNE_FS_TEXT || {};
  window.__CNE_FS_IMAGES = window.__CNE_FS_IMAGES || {};
  window.__CNE_FS_url = function (path) {
    if (!path) return null;
    var k = String(path).replace(/^\.\//, '');
    var dec = decodeURIComponent(k);
    var m = window.__CNE_FS_MAP;
    if (m[k]) return m[k];
    if (m[dec]) return m[dec];
    // 只登记过路径（音频等）：返回占位真值让 Assets.exists() 判为存在，
    // 真正加载仍由 lime 按原 URL 完成。
    var all = window.__CNE_ALL;
    if (all && (all[k] === "index" || all[dec] === "index")) return true;
    return null;
};

  // 先登记清单里的全部路径（含音频），供 exists() 判断
  window.__CNE_registerAll = function () {
    var list = window.__CNE_ASSETS || [];
    for (var i = 0; i < list.length; i++) {
      var id = list[i] && list[i].id;
      if (!id) continue;
      window.__CNE_ALL[decodeURIComponent(id)] = list[i].t || "blob";
    }
  };

  window.__CNE_FS_prepareAll = function (onProgress) {
    var list = window.__CNE_ASSETS || [];
    var paths = [], seen = {};
    for (var i = 0; i < list.length; i++) {
      var id = list[i] && list[i].id;
      if (!id) continue;
      var p = decodeURIComponent(id);
      // 音频/视频只登记路径（见 __CNE_registerAll），不建 blob
      if ((list[i].t || "blob") === "index") continue;
      if (!seen[p]) { seen[p] = 1; paths.push(p); }
    }
    var total = paths.length, done = 0, idx = 0, failed = 0;
    var store = Promise.resolve(null);

    // plain fetch into memory blobs: a cache.match per file made the first boot
    // crawl through 990 disk lookups, which is exactly what felt like a freeze
    function loadOne(url) {
      return fetch(url).then(function (r) {
        if (!r.ok) throw 0;
        return r.blob();
      });
    }

    return store.then(function (cache) {
      function next() {
        if (idx >= total) return Promise.resolve();
        var p = paths[idx++], url = './' + p;
        if (window.__CNE_FS_MAP[p]) { done++; if (onProgress) onProgress(done, total, failed); return next(); }
        return loadOne(url).then(function (b) {
          var blobUrl = URL.createObjectURL(b);
          window.__CNE_FS_MAP[p] = blobUrl;
          // 文本：现在读出来，之后同步交付
          if (/\.(txt|json|xml|hx)$/i.test(p)) {
            return b.text().then(function (t) { window.__CNE_FS_TEXT[p] = t; });
          }
          // 图片：必须【真的解码完成】再放起来。
          // lime 的 Image.fromFile 在 HTML5 上是异步的，拿到未解码的图会得到空白贴图。
          if (/\.(png|jpe?g|gif|webp|bmp)$/i.test(p)) {
            return new Promise(function (res) {
              var el = new Image();
              el.onload = function () { window.__CNE_FS_IMAGES[p] = el; res(); };
              el.onerror = function () { res(); };
              el.src = blobUrl;
            });
          }
        }).catch(function () {
          failed++;
        }).then(function () {
          done++;
          if (onProgress) onProgress(done, total, failed);
          return next();
        });
      }
      var ws = [];
      for (var w = 0; w < 6; w++) ws.push(next());
      return Promise.all(ws).then(function () { return failed; });
    });
  };

  window.__cneStart = function () {
    if (window.__cneStarted) return;
    window.__cneStarted = true;
    var gate = document.getElementById('cne-gate');
    function finish() {
      if (gate && gate.parentNode) gate.parentNode.removeChild(gate);
      if (window.__cneEmbed) window.__cneEmbed();
    }
    if (window.__CNE_registerAll) window.__CNE_registerAll();
    if (!gate || !window.__CNE_FS_prepareAll) { finish(); return; }
    var label = gate.querySelector('div');
    if (label) label.textContent = '正在载入资源 0 / 0';
    window.__CNE_FS_prepareAll(function (done, total, failed) {
      if (label) label.textContent = '正在载入资源 ' + done + ' / ' + total + (failed ? '  失败 ' + failed : '');
    }).then(finish, finish);
  };

  document.addEventListener('pointerdown', window.__cneStart, true);
  document.addEventListener('keydown', window.__cneStart, true);

  // 打开页面就自动开始预热资源，让用户能看到"正在载入资源 x/y"的进度；
  // 真正启动引擎仍然等第一次手势（浏览器要求用户交互后才允许启动音频）。
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function () { window.__cneStart(); });
  } else {
    window.__cneStart();
  }
})();
</script>
<div id="cne-gate" style="position:fixed;inset:0;z-index:2147483640;display:flex;align-items:center;justify-content:center;background:#0d0d12;color:#e8e8f0;font:600 20px system-ui,sans-serif;cursor:pointer;user-select:none;text-align:center"><div>点击开始<br><span style="font:400 13px system-ui,sans-serif;opacity:.65">tap to start</span></div></div>"""

# the asset table is unreadable at runtime on the inlined web build, so the build
# also writes the flat list of ids next to the engine and the page loads it first
if 'asset-ids.js' not in html:
    tag = '<script type="text/javascript" src="./asset-ids.js"></script>'
    engine = re.search(r'<script[^>]*src="[^"]*CodenameEngine\.js', html)
    if engine:
        html = html[:engine.start()] + tag + NEWLINE + html[engine.start():]
    elif '</head>' in html:
        html = html.replace('</head>', tag + NEWLINE + '</head>', 1)

# browsers only allow audio after a gesture; the engine starts from the first tap
# the wrapper stays inside the original script tag, and the gate markup is added
# at the end of the body so no script tag is ever nested inside another one
# 每次都重新注入：先删掉旧的 gate 脚本/门元素，再插新的。
# 否则改了 GATE 的内容（比如新增 __CNE_ALL 登记）也不会生效。
if 'cne-gate' in html:
    # 删旧门元素
    html = re.sub(r'<div id="cne-gate"[^>]*>.*?</div>', '', html, flags=re.S)
    # 删旧 gate 脚本块
    html = re.sub(r'<script>\s*\(function \(\) \{\s*if \(window\.__cneGateInstalled\).*?</script>', '', html, flags=re.S)
    # 还原 __cneEmbed 包装，稍后重做
    html = re.sub(r'window\.__cneEmbed = function \(\) \{ lime\.embed\(([^;]*?)\); \};',
                  lambda m: 'lime.embed(' + m.group(1) + ');', html, count=1)

if 'window.__cneEmbed' not in html:
    # 包成"等 lime 就绪再启动"：eep-web.js 是大文件(约 4MB)，预热完成时它未必已经
    # 执行完，直接调 lime.embed 会抛 'lime is not defined'，引擎就永远起不来。
    html = re.sub(r'lime\.embed\s*\(([^;]*?)\);',
                  lambda m: ('window.__cneEmbed = function () {' + NEWLINE +
                             '    var args = [' + m.group(1) + '];' + NEWLINE +
                             '    function go() {' + NEWLINE +
                             '      if (window.lime && typeof window.lime.embed === "function") {' + NEWLINE +
                             '        try { window.lime.embed.apply(window.lime, args); return true; } catch (e) { console.warn("[cne] lime.embed 失败: " + e); return true; }' + NEWLINE +
                             '      }' + NEWLINE +
                             '      return false;' + NEWLINE +
                             '    }' + NEWLINE +
                             '    if (go()) return;' + NEWLINE +
                             '    var n = 0;' + NEWLINE +
                             '    var t = setInterval(function () {' + NEWLINE +
                             '      if (go() || ++n > 600) { clearInterval(t); if (n > 600) console.error("[cne] 等待 lime 超时，引擎未启动"); }' + NEWLINE +
                             '    }, 100);' + NEWLINE +
                             '  };'),
                  html, count=1)

if '</body>' in html:
    html = html.replace('</body>', GATE + NEWLINE + '</body>', 1)
else:
    html = html + NEWLINE + GATE

# 注入运行时诊断面板：必须在游戏脚本之前，才能抓到引擎的全部 console 输出。
DIAG_SRC = '.github/scripts/diag-overlay.js'
if os.path.exists(DIAG_SRC):
    diag = open(DIAG_SRC, encoding='utf-8').read()
    if '__cneDiag' not in html:
        tag = '<script type="text/javascript">' + NEWLINE + diag + NEWLINE + '</script>'
        # 插到第一个 <script>（游戏入口）之前
        m0 = re.search(r'<script[^>]*src=', html)
        if m0:
            html = html[:m0.start()] + tag + NEWLINE + html[m0.start():]
            print('  [ok] 已注入运行时诊断面板（游戏脚本之前）')
        elif '</head>' in html:
            html = html.replace('</head>', tag + NEWLINE + '</head>', 1)
            print('  [ok] 已注入运行时诊断面板（head 末尾）')
        else:
            html = tag + NEWLINE + html
            print('  [ok] 已注入运行时诊断面板（文件开头）')
    else:
        print('  [skip] 诊断面板已存在')
else:
    print('  [warn] 找不到 %s，跳过诊断面板注入' % DIAG_SRC)

rev = os.environ.get('GITHUB_SHA', '')[:7]
if rev:
    html = re.sub(r'(src="[^"]*\.js)(\?[^"]*)?(")',
                  lambda m: m.group(1) + '?v=' + rev + m.group(3), html)

open(TARGET, 'w', encoding='utf-8').write(html)
print('index.html patched, rev=%s, pad=%s' % (rev, 'cne-pad' in html))
