#!/usr/bin/env python3
"""给构建出的 index.html 注入 web 运行必需的机制。

注入内容：
  1. 内存磁盘（__CNE_FS_*）：项目自己的 openfl/utils/Assets.hx 会先查它。
     - 图片/字体/文本：拉成 blob；图片还要等解码完成（lime 的 Image.fromFile
       在 HTML5 上是异步的，拿未解码的图会得到空白贴图）。
     - 音频/视频：只登记路径（让 exists() 判为存在），不建 blob。
  2. 点击开始门 + 触控层 + 音频解锁。
  3. 等 lime 就绪再启动引擎，并把 Howler 的 HTML5 音频池调大。
  4. 注入运行时诊断面板（diag-overlay.js）。
"""
import os
import re

PAD = ".github/scripts/touch-controls.html"
TARGET = os.environ.get("CNE_INDEX", "export/release/html5/bin/index.html")
NEWLINE = chr(10)

html = open(TARGET, encoding="utf-8").read()

# ---------- 1. 触控层 ----------
if os.path.exists(PAD):
    pad = open(PAD, encoding="utf-8").read()
    if "cne-pad" in html:
        start = html.index('<div id="cne-pad">')
        end = html.index("</script>", start) + len("</script>")
        html = html[:start] + pad + html[end:]
    elif "</body>" in html:
        html = html.replace("</body>", pad + NEWLINE + "</body>", 1)
    else:
        html = html + NEWLINE + pad

# ---------- 1.5 引用 asset-ids.js（资源清单，由 gen_asset_ids.py 生成）----------
# 内存磁盘的预热列表就来自它；HTML 里没有这个 <script>，__CNE_ASSETS 就是空的，
# 于是登记=0、blob=0，所有资源查询都会失败。
if "asset-ids.js" not in html:
    tag = '<script type="text/javascript" src="./asset-ids.js"></script>'
    m0 = re.search(r"<script[^>]*src=", html)
    if m0:
        html = html[:m0.start()] + tag + NEWLINE + html[m0.start():]
    elif "</head>" in html:
        html = html.replace("</head>", tag + NEWLINE + "</head>", 1)
    else:
        html = tag + NEWLINE + html
    print("  [ok] 已引用 asset-ids.js（资源清单）")
else:
    print("  [skip] asset-ids.js 已引用")

# ---------- 2. 门 + 内存磁盘 ----------
GATE = """<script>
(function () {
  if (window.__cneGateInstalled) return;
  window.__cneGateInstalled = true;

  window.__CNE_FS_MAP = window.__CNE_FS_MAP || {};
  window.__CNE_FS_TEXT = window.__CNE_FS_TEXT || {};
  window.__CNE_FS_IMAGES = window.__CNE_FS_IMAGES || {};
  window.__CNE_ALL = window.__CNE_ALL || {};

  window.__CNE_FS_url = function (path) {
    if (!path) return null;
    var k = String(path).replace(/^\\.\\//, "");
    var dec = decodeURIComponent(k);
    var m = window.__CNE_FS_MAP;
    if (m[k]) return m[k];
    if (m[dec]) return m[dec];
    var all = window.__CNE_ALL;
    if (all && (all[k] === "index" || all[dec] === "index")) return true;
    return null;
  };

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
      if ((list[i].t || "blob") === "index") continue;
      if (!seen[p]) { seen[p] = 1; paths.push(p); }
    }
    var total = paths.length, done = 0, idx = 0, failed = 0;

    function next() {
      if (idx >= total) return Promise.resolve();
      var p = paths[idx++], url = "./" + p;
      if (window.__CNE_FS_MAP[p]) { done++; if (onProgress) onProgress(done, total, failed); return next(); }
      return fetch(url).then(function (r) {
        if (!r.ok) throw 0;
        return r.blob();
      }).then(function (b) {
        var blobUrl = URL.createObjectURL(b);
        window.__CNE_FS_MAP[p] = blobUrl;
        if (/\\.(txt|json|xml|hx|frag|vert|md|csv)$/i.test(p)) {
          return b.text().then(function (t) { window.__CNE_FS_TEXT[p] = t; });
        }
        // 图片必须真的解码完成再放起来（见文件头说明）
        if (/\\.(png|jpe?g|gif|webp|bmp)$/i.test(p)) {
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
  };

  window.__cneStart = function () {
    if (window.__cneStarted) return;
    window.__cneStarted = true;
    var gate = document.getElementById("cne-gate");
    function finish() {
      if (gate && gate.parentNode) gate.parentNode.removeChild(gate);
      if (window.__cneEmbed) window.__cneEmbed();
    }
    if (window.__CNE_registerAll) window.__CNE_registerAll();
    if (!gate || !window.__CNE_FS_prepareAll) { finish(); return; }
    var label = gate.querySelector("div");
    if (label) label.textContent = "正在载入资源 0 / 0";
    window.__CNE_FS_prepareAll(function (done, total, failed) {
      if (label) label.textContent = "正在载入资源 " + done + " / " + total + (failed ? "  失败 " + failed : "");
    }).then(finish, finish);
  };

  document.addEventListener("pointerdown", window.__cneStart, true);
  document.addEventListener("keydown", window.__cneStart, true);

  // 打开页面就自动开始预热（能看到进度，否则像卡死）；
  // 真正启动引擎仍等第一次手势（浏览器要求用户交互后才允许启动音频）。
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", function () { window.__cneStart(); });
  } else {
    window.__cneStart();
  }
})();
</script>
<div id="cne-gate" style="position:fixed;inset:0;z-index:2147483640;display:flex;align-items:center;justify-content:center;background:#0d0d12;color:#e8e8f0;font:600 20px system-ui,sans-serif;cursor:pointer;user-select:none;text-align:center"><div>点击开始<br><span style="font:400 13px system-ui,sans-serif;opacity:.65">tap to start</span></div></div>"""

# 每次都重新注入门（先删旧的），否则改了逻辑也不会生效
if "cne-gate" in html:
    html = re.sub(r'<div id="cne-gate"[^>]*>.*?</div>', "", html, flags=re.S)
    html = re.sub(r"<script>\s*\(function \(\) \{\s*if \(window\.__cneGateInstalled\).*?</script>", "", html, flags=re.S)

# 把 lime.embed 包成「等 lime 就绪再启动 + 调大音频池」
def _embed_repl(m):
    q = chr(39)
    return ("window.__cneEmbed = function () {" + NEWLINE
            + "    var args = [" + m.group(1) + "];" + NEWLINE
            + "    function go() {" + NEWLINE
            + "      if (window.lime && typeof window.lime.embed === " + q + "function" + q + ") {" + NEWLINE
            + "        try {" + NEWLINE
            + "          if (window.Howler) window.Howler.html5PoolSize = 256;" + NEWLINE
            + "          window.lime.embed.apply(window.lime, args);" + NEWLINE
            + "          return true;" + NEWLINE
            + "        } catch (e) { console.warn(" + q + "[cne] lime.embed failed: " + q + " + e); return true; }" + NEWLINE
            + "      }" + NEWLINE
            + "      return false;" + NEWLINE
            + "    }" + NEWLINE
            + "    if (go()) return;" + NEWLINE
            + "    var n = 0;" + NEWLINE
            + "    var t = setInterval(function () {" + NEWLINE
            + "      if (go() || ++n > 600) { clearInterval(t); if (n > 600) console.error(" + q + "[cne] wait lime timeout" + q + "); }" + NEWLINE
            + "    }, 100);" + NEWLINE
            + "  };")

if "window.__cneEmbed" not in html:
    html = re.sub(r"lime\.embed\s*\(([^;]*?)\);", _embed_repl, html, count=1)

if "</body>" in html:
    html = html.replace("</body>", GATE + NEWLINE + "</body>", 1)
else:
    html = html + NEWLINE + GATE

# ---------- 3. 诊断面板 ----------
DIAG_SRC = ".github/scripts/diag-overlay.js"
if os.path.exists(DIAG_SRC):
    diag = open(DIAG_SRC, encoding="utf-8").read()
    html = re.sub(r"CNE 运行时诊断面板[\s\S]*?</script>", "", html, count=1)
    tag = '<script type="text/javascript">' + NEWLINE + diag + NEWLINE + "</script>"
    m0 = re.search(r"<script[^>]*src=", html)
    if m0:
        html = html[:m0.start()] + tag + NEWLINE + html[m0.start():]
        print("  [ok] 已注入诊断面板（游戏脚本之前）")
    elif "</head>" in html:
        html = html.replace("</head>", tag + NEWLINE + "</head>", 1)
        print("  [ok] 已注入诊断面板（head 末尾）")
    else:
        html = tag + NEWLINE + html
        print("  [ok] 已注入诊断面板（文件开头）")

rev = os.environ.get("GITHUB_SHA", "")[:7]
if rev:
    html = re.sub(r'(src="[^"]*\.js)(\?[^"]*)?(")', lambda m: m.group(1) + "?v=" + rev + m.group(3), html)

open(TARGET, "w", encoding="utf-8").write(html)
print("index.html patched, rev=%s, pad=%s" % (rev, "cne-pad" in html))