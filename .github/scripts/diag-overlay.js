/* =========================================================================
   CNE 运行时诊断面板（EEP Web）
   由 .github/scripts/patch_index.py 自动注入到 index.html。
   目的：把引擎运行时一切可探测的数据实时显示出来，并抓取全部日志，
        出现问题时不用猜、也不用开控制台。
   ========================================================================= */
(function () {
  if (window.__cneDiag) return;
  window.__cneDiag = true;

  var T0 = Date.now();
  var MAX_LOGS = 3000;
  var logs = [];          // {t, lvl, text}
  var logFilter = 'all';
  var paused = false;

  // ---------- 1. 日志捕获（要在游戏脚本之前装好） ----------
  function push(lvl, text) {
    if (paused) return;
    var e = { t: Date.now() - T0, lvl: lvl, text: String(text).slice(0, 2000) };
    logs.push(e);
    if (logs.length > MAX_LOGS) logs.splice(0, logs.length - MAX_LOGS);
    if (panel && panel.style.display !== 'none') renderLogs();
  }

  ['log', 'info', 'debug', 'warn', 'error'].forEach(function (lv) {
    var orig = console[lv];
    console[lv] = function () {
      var parts = Array.prototype.map.call(arguments, function (a) {
        if (a === null) return 'null';
        if (a === undefined) return 'undefined';
        if (typeof a === 'object') {
          try { return JSON.stringify(a); } catch (e) { return '[object]'; }
        }
        return String(a);
      });
      push(lv, parts.join(' '));
      try { orig.apply(console, arguments); } catch (e) {}
    };
  });

  window.addEventListener('error', function (ev) {
    push('error', '[window.onerror] ' + (ev.message || '?') + '  @' + (ev.filename || '?') + ':' + (ev.lineno || '?') +
      (ev.error && ev.error.stack ? '\n' + ev.error.stack : ''));
  }, true);
  window.addEventListener('unhandledrejection', function (ev) {
    var r = ev.reason;
    push('error', '[unhandledrejection] ' + ((r && (r.stack || r.message)) || r));
  });

  // ---------- 2. 网络 ----------
  var net = { total: 0, failed: 0, byStatus: {}, last: [] };
  try {
    var of = window.fetch;
    if (of) {
      window.fetch = function () {
        var url = String(arguments[0]);
        net.total++;
        return of.apply(this, arguments).then(function (r) {
          net.byStatus[r.status] = (net.byStatus[r.status] || 0) + 1;
          if (!r.ok) net.failed++;
          net.last.push({ t: Date.now() - T0, url: url.slice(-70), status: r.status });
          if (net.last.length > 60) net.last.shift();
          return r;
        }, function (e) { net.failed++; push('warn', '[fetch失败] ' + url.slice(-80) + ' ' + e); throw e; });
      };
    }
    if (window.XMLHttpRequest) {
      var oo = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function (m, u) {
        net.total++;
        this.addEventListener('load', function () {
          net.byStatus[this.status] = (net.byStatus[this.status] || 0) + 1;
          if (this.status >= 400) net.failed++;
          net.last.push({ t: Date.now() - T0, url: String(u).slice(-70), status: this.status });
          if (net.last.length > 60) net.last.shift();
        });
        this.addEventListener('error', function () { net.failed++; });
        return oo.apply(this, arguments);
      };
    }
  } catch (e) {}

  // ---------- 3. 帧率 / 帧时波动 ----------
  var fps = { frames: 0, last: 0, fps: 0, hist: [], min: 999, max: 0, longFrames: 0 };
  (function tick(ts) {
    if (fps.last) {
      var dt = ts - fps.last;
      if (dt > 0) {
        var f = 1000 / dt;
        fps.hist.push(f);
        if (fps.hist.length > 240) fps.hist.shift();
        fps.fps = Math.round(f * 10) / 10;
        if (f < fps.min) fps.min = Math.round(f);
        if (f > fps.max) fps.max = Math.round(f);
        if (dt > 100) fps.longFrames++;   // >100ms 视为卡顿帧
        fps.jitter = fps.hist.length > 2 ? Math.round(std(fps.hist) * 10) / 10 : 0;
      }
    }
    fps.last = ts;
    fps.frames++;
    requestAnimationFrame(tick);
  })(performance.now());

  function std(a) {
    var m = a.reduce(function (x, y) { return x + y; }, 0) / a.length;
    var v = a.reduce(function (x, y) { return x + (y - m) * (y - m); }, 0) / a.length;
    return Math.sqrt(v);
  }

  // ---------- 4. 长任务（主线程阻塞） ----------
  var perf = { longTasks: 0, longTotal: 0, longMax: 0 };
  try {
    if (window.PerformanceObserver) {
      new PerformanceObserver(function (list) {
        list.getEntries().forEach(function (e) {
          perf.longTasks++;
          perf.longTotal += e.duration;
          if (e.duration > perf.longMax) perf.longMax = Math.round(e.duration);
        });
      }).observe({ entryTypes: ['longtask'] });
    }
  } catch (e) {}

  // ---------- 5. 内存 ----------
  function mem() {
    var out = { heap: null, heapTotal: null, heapLimit: null };
    try {
      if (performance.memory) {
        out.heap = Math.round(performance.memory.usedJSHeapSize / 1048576);
        out.heapTotal = Math.round(performance.memory.totalJSHeapSize / 1048576);
        out.heapLimit = Math.round(performance.memory.jsHeapSizeLimit / 1048576);
      }
    } catch (e) {}
    return out;
  }

  // ---------- 6. WebGL / canvas ----------
  function canvasInfo() {
    var cv = document.querySelectorAll('canvas');
    var r = { count: cv.length };
    if (cv[0]) {
      var c = cv[0];
      var b = c.getBoundingClientRect();
      r.css = Math.round(b.width) + 'x' + Math.round(b.height);
      r.attr = c.width + 'x' + c.height;
      try {
        var g = c.getContext('webgl2') || c.getContext('webgl');
        if (g) {
          r.ctx = g instanceof WebGL2RenderingContext ? 'webgl2' : 'webgl1';
          r.lost = g.isContextLost ? g.isContextLost() : 'n/a';
          try {
            var dbg = g.getExtension('WEBGL_debug_renderer_info');
            if (dbg) r.gpu = g.getParameter(dbg.UNMASKED_RENDERER_WEBGL);
          } catch (e) {}
          r.maxTex = g.getParameter(g.MAX_TEXTURE_SIZE);
          r.viewport = (function () { var v = g.getParameter(g.VIEWPORT); return v[2] + 'x' + v[3]; })();
        } else r.ctx = '拿不到!';
      } catch (e) { r.ctx = 'ERR:' + String(e).slice(0, 30); }
    }
    return r;
  }

  // ---------- 6.5 画面采样：判断屏幕是不是空的 ----------
  // 从 canvas 上采几个点，看是否都是同一种颜色（全黑/全透明 = 没画出东西）。
  function sampleScreen() {
    var cv = document.querySelectorAll('canvas')[0];
    if (!cv) return { ok: false, why: 'no canvas' };
    try {
      var gl = cv.getContext('webgl2') || cv.getContext('webgl');
      if (!gl) return { ok: false, why: 'no gl' };
      var w = cv.width, h = cv.height;
      var pts = [[0.5, 0.5], [0.25, 0.25], [0.75, 0.25], [0.25, 0.75], [0.75, 0.75], [0.5, 0.15], [0.5, 0.85]];
      var buf = new Uint8Array(4);
      var cols = [], nonBlack = 0, distinct = {};
      for (var i = 0; i < pts.length; i++) {
        var x = Math.floor(pts[i][0] * w), y = Math.floor(pts[i][1] * h);
        gl.readPixels(x, y, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, buf);
        var key = buf[0] + ',' + buf[1] + ',' + buf[2] + ',' + buf[3];
        cols.push(key);
        distinct[key] = 1;
        if (buf[0] > 8 || buf[1] > 8 || buf[2] > 8) nonBlack++;
      }
      return { ok: true, cols: cols, distinct: Object.keys(distinct).length, nonBlack: nonBlack, total: pts.length };
    } catch (e) { return { ok: false, why: String(e).slice(0, 60) }; }
  }

  // ---------- 7. 面板 UI ----------
  var panel = null, logBox = null, logBar = null, tabs = {};   // logBar 要提到外层：syncTabs 会用到

  function el(tag, css, txt) {
    var e = document.createElement(tag);
    if (css) e.style.cssText = css;
    if (txt != null) e.textContent = txt;
    return e;
  }

  function build() {
    if (panel) return;
    panel = el('div', [
      'position:fixed', 'right:0', 'top:0', 'bottom:0', 'width:min(430px, 92vw)',
      'z-index:2147483600', 'background:rgba(10,11,16,.94)', 'color:#e8e8f0',
      'font:11.5px/1.45 ui-monospace,Menlo,Consolas,monospace',
      'display:flex', 'flex-direction:column', 'box-shadow:-2px 0 18px rgba(0,0,0,.6)',
      'backdrop-filter:blur(4px)'
    ].join(';'));

    // 头部
    var head = el('div', 'display:flex;align-items:center;gap:6px;padding:8px 10px;background:#171922;border-bottom:1px solid #2a2d3a;flex:0 0 auto');
    var title = el('div', 'font-weight:700;color:#7fd4ff;font-size:12.5px;flex:1', 'EEP 运行时诊断');
    tabs.stats = el('button', btnCss(true), '数据');
    tabs.logs = el('button', btnCss(false), '日志');
    tabs.net = el('button', btnCss(false), '网络');
    var min = el('button', btnCss(false), '—');
    min.title = '收起';
    min.onclick = function () { panel.style.display = 'none'; fab.style.display = 'block'; };
    head.appendChild(title);
    head.appendChild(tabs.stats); head.appendChild(tabs.logs); head.appendChild(tabs.net); head.appendChild(min);

    // 内容区
    var body = el('div', 'flex:1 1 auto;overflow:auto;padding:8px 10px');

    var statsBox = el('pre', 'white-space:pre-wrap;word-break:break-all;margin:0;color:#cfd6e6');
    var logWrap = el('div', 'display:none');
    logBar = el('div', 'display:flex;gap:4px;flex-wrap:wrap;margin-bottom:6px');
    ['all', 'error', 'warn', 'log'].forEach(function (lv) {
      var b = el('button', btnCss(lv === 'all'), lv.toUpperCase());
      b.onclick = function () { logFilter = lv; syncTabs(); renderLogs(); };
      b.dataset.lv = lv;
      logBar.appendChild(b);
    });
    var pauseBtn = el('button', btnCss(false), '暂停');
    pauseBtn.onclick = function () { paused = !paused; pauseBtn.textContent = paused ? '继续' : '暂停'; };
    var clearBtn = el('button', btnCss(false), '清空');
    clearBtn.onclick = function () { logs.length = 0; renderLogs(); };
    var dlBtn = el('button', btnCss(false), '下载');
    dlBtn.onclick = function () {
      var text = logs.map(function (e) { return '[' + (e.t / 1000).toFixed(2) + 's][' + e.lvl + '] ' + e.text; }).join('\n');
      var a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([text], { type: 'text/plain' }));
      a.download = 'eep-log-' + new Date().toISOString().replace(/[:.]/g, '-') + '.txt';
      a.click();
    };
    logBar.appendChild(pauseBtn); logBar.appendChild(clearBtn); logBar.appendChild(dlBtn);
    logWrap.appendChild(logBar);

    logBox = el('pre', 'white-space:pre-wrap;word-break:break-all;margin:0');
    logWrap.appendChild(logBox);

    var netBox = el('pre', 'white-space:pre-wrap;word-break:break-all;margin:0;display:none;color:#cfd6e6');

    body.appendChild(statsBox); body.appendChild(logWrap); body.appendChild(netBox);
    panel.appendChild(head); panel.appendChild(body);
    document.body.appendChild(panel);

    // 折叠后的小按钮
    fab = el('button', [
      'position:fixed', 'right:8px', 'top:8px', 'z-index:2147483601', 'display:none',
      'padding:6px 10px', 'border-radius:8px', 'border:1px solid #3a3f52',
      'background:rgba(23,25,34,.92)', 'color:#7fd4ff', 'font:600 12px system-ui'
    ].join(';'), '📊 诊断');
    fab.onclick = function () { panel.style.display = 'flex'; fab.style.display = 'none'; };
    document.body.appendChild(fab);

    tabs.stats.onclick = function () { show('stats'); };
    tabs.logs.onclick = function () { show('logs'); };
    tabs.net.onclick = function () { show('net'); };

    function show(which) {
      statsBox.style.display = which === 'stats' ? 'block' : 'none';
      logWrap.style.display = which === 'logs' ? 'block' : 'none';
      netBox.style.display = which === 'net' ? 'block' : 'none';
      tabs.stats.style.cssText = btnCss(which === 'stats');
      tabs.logs.style.cssText = btnCss(which === 'logs');
      tabs.net.style.cssText = btnCss(which === 'net');
      if (which === 'net') renderNet();
      if (which === 'logs') renderLogs();
      panel.__which = which;
    }
    show('stats');
  }

  var fab = null;
  function btnCss(active) {
    return [
      'padding:3px 8px', 'border-radius:6px', 'cursor:pointer', 'font:600 11px system-ui',
      'border:1px solid ' + (active ? '#5aa9ff' : '#333849'),
      'background:' + (active ? 'rgba(90,169,255,.25)' : 'transparent'),
      'color:' + (active ? '#cfe6ff' : '#9aa3b8')
    ].join(';');
  }

  function renderLogs() {
    if (!logBox) return;
    var arr = logs.filter(function (e) {
      if (logFilter === 'all') return true;
      if (logFilter === 'error') return e.lvl === 'error';
      if (logFilter === 'warn') return e.lvl === 'warn' || e.lvl === 'error';
      return e.lvl === 'log' || e.lvl === 'info' || e.lvl === 'debug';
    });
    var tail = arr.slice(-400);
    // 用 textContent 组装，避免转义问题
    logBox.textContent = tail.map(function (e) {
      return '[' + (e.t / 1000).toFixed(2) + 's] ' + e.lvl.toUpperCase() + ': ' + e.text;
    }).join('\n');
    logBox.scrollTop = logBox.scrollHeight;
  }

  // 同步"日志筛选"按钮的高亮状态（原来漏了定义，点按钮会抛 ReferenceError）
  function syncTabs() {
    if (!logBar) return;
    for (var i = 0; i < logBar.children.length; i++) {
      var b = logBar.children[i];
      if (!b.dataset || !b.dataset.lv) continue;
      b.style.cssText = btnCss(b.dataset.lv === logFilter);
    }
  }

  function renderNet() {
    var lines = [];
    lines.push('请求总数: ' + net.total + '   失败: ' + net.failed);
    lines.push('按状态码: ' + JSON.stringify(net.byStatus));
    lines.push('');
    lines.push('--- 最近请求 ---');
    net.last.slice(-40).forEach(function (r) {
      lines.push('[' + (r.t / 1000).toFixed(2) + 's] ' + r.status + '  ' + r.url);
    });
    var nb = panel.querySelectorAll('pre')[2];
    if (nb) nb.textContent = lines.join('\n');
  }

  function renderStats() {
    if (!panel) return;
    var m = mem(), c = canvasInfo();
    var fsMap = (function () { try { return Object.keys(window.__CNE_FS_MAP || {}).length; } catch (e) { return '-'; } })();
    var fsAssets = (function () { try { return (window.__CNE_ASSETS || []).length; } catch (e) { return '-'; } })();
    var gate = document.getElementById('cne-gate');
    var up = (Date.now() - T0) / 1000;

    var L = [];
    L.push('运行时间      ' + up.toFixed(1) + ' s');
    L.push('');
    L.push('== 帧率 ==');
    L.push('  当前 FPS    ' + fps.fps);
    L.push('  最小/最大   ' + (fps.min === 999 ? '-' : fps.min) + ' / ' + fps.max);
    L.push('  帧波动(σ)   ' + (fps.jitter != null ? fps.jitter : '-'));
    L.push('  总帧数      ' + fps.frames);
    L.push('  卡顿帧(>100ms) ' + fps.longFrames);
    L.push('');
    L.push('== 主线程长任务 ==');
    L.push('  次数        ' + perf.longTasks);
    L.push('  累计        ' + Math.round(perf.longTotal) + ' ms');
    L.push('  最长        ' + perf.longMax + ' ms');
    L.push('');
    L.push('== 内存（JS 堆）==');
    L.push('  已用        ' + (m.heap == null ? '不可用（非 Chrome）' : m.heap + ' MB'));
    L.push('  已分配      ' + (m.heapTotal == null ? '-' : m.heapTotal + ' MB'));
    L.push('  上限        ' + (m.heapLimit == null ? '-' : m.heapLimit + ' MB'));
    L.push('');
    L.push('== 渲染 ==');
    L.push('  canvas 数   ' + c.count);
    if (c.count) {
      L.push('  CSS 尺寸    ' + c.css);
      L.push('  位图尺寸    ' + c.attr);
      L.push('  上下文      ' + c.ctx + (c.lost ? '  lost=' + c.lost : ''));
      L.push('  视口        ' + (c.viewport || '-'));
      L.push('  最大纹理    ' + (c.maxTex || '-'));
      L.push('  GPU         ' + (c.gpu || '(未暴露)'));
    }
    L.push('');
    L.push('== 资源（内存磁盘）==');
    L.push('  已预热      ' + fsMap);
    L.push('  清单条目    ' + fsAssets);
    L.push('  载入门      ' + (gate ? '显示中' : '已消失'));
    L.push('  cneStarted  ' + !!window.__cneStarted);
    L.push('');
    L.push('== 网络 ==');
    L.push('  请求        ' + net.total + '（失败 ' + net.failed + '）');
    L.push('');
    L.push('== 环境 ==');
    L.push('  dpr         ' + window.devicePixelRatio);
    L.push('  屏          ' + screen.width + 'x' + screen.height);
    L.push('  日志条数    ' + logs.length);

    var sb = panel.querySelectorAll('pre')[0];
    if (sb) sb.textContent = L.join('\n');
  }

  // ---------- 日志上传：把浏览器里的日志送到服务端，agent 可以直接读 ----------
  // 只发新增的条目（增量），避免每次重发全量。
  var uploadCursor = 0;
  var uploadFails = 0;
  function uploadLogs(force) {
    try {
      if (!logs.length) return;
      if (!force && logs.length - uploadCursor < 20) return;   // 攒够 20 条再发
      var batch = logs.slice(uploadCursor);
      if (!batch.length) return;
      uploadCursor = logs.length;
      var text = batch.map(function (e) {
        return "[" + (e.t / 1000).toFixed(2) + "s][" + e.lvl + "] " + e.text;
      }).join("\n");
      fetch("/__log", { method: "POST", body: text }).catch(function () { uploadFails++; });
    } catch (e) {}
  }

  // ---------- 自动摘要：每隔一段时间把关键数据写进日志 ----------
  // 这样即使面板点不开，用户"下载"日志也能把现场完整带出来。
  var lastSummary = 0;
  function autoSummary() {
    var now = Date.now();
    if (now - lastSummary < 5000) return;
    lastSummary = now;
    var c = canvasInfo(), m = mem();
    var fsMap = 0, fsAll = 0, fsImgs = 0;
    var probe = "-";
    try {
      fsImgs = Object.keys(window.__CNE_FS_IMAGES || {}).length;
      // 探测几个关键资源在内存磁盘里的可见性
      var keys = ['assets/images/menus/transitionSpr.png', 'flixel/images/logo/default.png',
                  'assets/images/alphabet.png', 'assets/data/alphabet.xml'];
      var res = [];
      for (var q = 0; q < keys.length; q++) {
        var k = keys[q], hit = "?";
        try {
          hit = "M" + (window.__CNE_FS_MAP && window.__CNE_FS_MAP[k] ? "1" : "0") +
                "I" + (window.__CNE_FS_IMAGES && window.__CNE_FS_IMAGES[k] ? "1" : "0") +
                "A" + (window.__CNE_ALL && window.__CNE_ALL[k] ? "1" : "0");
        } catch (e) {}
        res.push(k.split("/").pop() + "=" + hit);
      }
      probe = res.join(" ");
    } catch (e) {}
    try { fsMap = Object.keys(window.__CNE_FS_MAP || {}).length; } catch (e) {}
    try { fsAll = Object.keys(window.__CNE_ALL || {}).length; } catch (e) {}
    push("log", "[诊断摘要] t=" + ((now - T0) / 1000).toFixed(1) + "s" +
      " fps=" + fps.fps + " min/max=" + (fps.min === 999 ? "-" : fps.min) + "/" + fps.max +
      " 帧数=" + fps.frames + " 卡顿帧=" + fps.longFrames +
      " 堆=" + (m.heap == null ? "?" : m.heap + "MB") +
      " canvas=" + c.count + (c.count ? "(" + c.css + " attr=" + c.attr + " ctx=" + c.ctx + " lost=" + c.lost + ")" : "") +
      " blob=" + fsMap + " 已解码图=" + fsImgs + " 登记=" + fsAll +
      " 门=" + (document.getElementById("cne-gate") ? "在" : "消失") +
      " 启动=" + !!window.__cneStarted +
      " 请求=" + net.total + "(失败" + net.failed + ")");
    var sc = sampleScreen();
    push("log", "[画面采样] " + (sc.ok ? ("非黑点 " + sc.nonBlack + "/" + sc.total + "  不同颜色数 " + sc.distinct + "  取样: " + sc.cols.join(" | ")) : ("失败: " + sc.why)));
    push("log", "[资源探测 M=blob I=已解码图 A=已登记] " + probe);
    uploadLogs(true);
  }

  // ---------- 启动 ----------
  function boot() {
    build();
    setInterval(function () {
      if (panel && panel.style.display !== 'none' && panel.__which === 'stats') renderStats();
      else renderStats();
    }, 1000);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
  setInterval(autoSummary, 2000);
  window.addEventListener('beforeunload', function () { uploadLogs(true); });
  window.addEventListener('pagehide', function () { uploadLogs(true); });

  // 对外暴露，方便从控制台调用
  window.__cneDiagUpload = function () { uploadLogs(true); };

  window.__cneDiagDump = function () {
    return {
      fps: { fps: fps.fps, min: fps.min, max: fps.max, jitter: fps.jitter, frames: fps.frames, longFrames: fps.longFrames },
      mem: mem(), canvas: canvasInfo(), net: { total: net.total, failed: net.failed },
      logs: logs.slice(-500),
      perf: perf
    };
  };
})();
