// Fill: make the page's main video fill its cell.
// Runs in the main process so it can reach every frame of a cell's page,
// including cross-origin iframes that the cell's own page script cannot touch.

const { webContents } = require('electron');

// Frames from these hosts are almost always ads, not the video you want
const AD_HOST = /(^|\.)(doubleclick\.net|googlesyndication\.com|googleadservices\.com|imasdk\.googleapis\.com|adnxs\.com|adsrvr\.org|amazon-adsystem\.com|taboola\.com|outbrain\.com|popads\.net|propellerads\.com|exoclick\.com|adsterra\.com|juicyads\.com|trafficjunky\.net|hilltopads\.net|a-ads\.com|ad\.[^.]+\.[^.]+|ads\.[^.]+\.[^.]+)$/i;

// --- Scripts run inside page frames -------------------------------------

// Lists the frame's videos with what we need to score them. Our own Fill
// style is switched off while measuring, so videos we hid still count.
const PROBE = `(() => {
  const st = document.getElementById('__mv_style');
  if (st) st.disabled = true;
  const vw = innerWidth, vh = innerHeight, out = [];
  document.querySelectorAll('video').forEach((v, i) => {
    v.setAttribute('data-mv-cand', String(i));
    const r = v.getBoundingClientRect();
    const w = Math.max(0, Math.min(r.right, vw) - Math.max(r.left, 0));
    const h = Math.max(0, Math.min(r.bottom, vh) - Math.max(r.top, 0));
    const cs = getComputedStyle(v);
    const hidden = cs.display === 'none' || cs.visibility === 'hidden' || +cs.opacity === 0;
    out.push({ i, area: hidden ? 0 : w * h, paused: v.paused, t: v.currentTime,
      d: v.duration, loop: v.loop, current: v.hasAttribute('data-mv') });
  });
  if (st) st.disabled = false;
  return { vw, vh, videos: out };
})()`;

// Removes Fill's marks; turns off built-in controls Fill switched on
const UNMARK = `document.querySelectorAll('[data-mv],[data-mv-anc],[data-mv-ctl]').forEach(e => {
    if (e.hasAttribute('data-mv-ctl')) { e.controls = false; e.removeAttribute('data-mv-ctl'); }
    e.removeAttribute('data-mv'); e.removeAttribute('data-mv-anc'); });`;

// Fill hides the site's controls; Clutch's own control bar takes over (play,
// sound, volume), so keep the browser's built-in controls off the video too.
// Also turns off ones an older version switched on.
const SHOW_CONTROLS = `(() => {
  const v = document.querySelector('video[data-mv]');
  if (v && v.hasAttribute('data-mv-ctl')) { v.controls = false; v.removeAttribute('data-mv-ctl'); }
  return !!v;
})()`;

// Removes every trace of Fill from a frame
const CLEAR = `(() => {
  const st = document.getElementById('__mv_style'); if (st) st.remove();
  ${UNMARK}
  return true;
})()`;

// Makes the element matching sel fill this frame's viewport and hides the rest
function applyScript(sel) {
  return `((sel) => {
    const t = document.querySelector(sel);
    if (!t) return false;
    ${UNMARK}
    t.setAttribute('data-mv', '1');
    for (let p = t.parentElement; p && p !== document.documentElement; p = p.parentElement)
      p.setAttribute('data-mv-anc', '1');
    let st = document.getElementById('__mv_style');
    if (!st) { st = document.createElement('style'); st.id = '__mv_style'; }
    // (re)attach last so it wins over the page's own styles
    document.documentElement.appendChild(st);
    st.textContent =
      'html,body{overflow:hidden!important;background:#000!important}'
      // Hide page chrome, player overlays and ads
      + 'body *:not([data-mv-anc]):not([data-mv]){visibility:hidden!important;pointer-events:none!important}'
      // Ancestors with transform/filter/contain trap position:fixed inside them; undo that
      + '[data-mv-anc]{transform:none!important;filter:none!important;contain:none!important;'
      + 'perspective:none!important;will-change:auto!important;backdrop-filter:none!important;'
      + 'background:transparent!important;overflow:visible!important;clip-path:none!important;'
      + 'mask:none!important;opacity:1!important}'
      + '[data-mv]{visibility:visible!important;pointer-events:auto!important;position:fixed!important;'
      + 'inset:0!important;top:0!important;left:0!important;width:100vw!important;height:100vh!important;'
      + 'max-width:none!important;max-height:none!important;min-width:0!important;min-height:0!important;'
      + 'margin:0!important;padding:0!important;border:0!important;z-index:2147483647!important;'
      + 'object-fit:contain!important;background:#000!important;transform:none!important;'
      + 'opacity:1!important;display:block!important}';
    return true;
  })(${JSON.stringify(sel)})`;
}

// --- Choosing the video ---------------------------------------------------

function isAdFrame(frame) {
  try { return AD_HOST.test(new URL(frame.url).hostname); } catch { return false; }
}

// Bigger is better; ads (short clips, ad hosts) and videos that never started lose
function score(v, frame, frameArea) {
  let s = Math.min(v.area, frameArea || v.area);
  if (!s) return 0;
  if (isAdFrame(frame)) s *= 0.02;
  if (Number.isFinite(v.d) && v.d > 0 && v.d < 75) s *= 0.15;   // short clip: likely an ad
  if (v.loop && Number.isFinite(v.d) && v.d < 180) s *= 0.3;    // looping teaser
  if (v.paused && v.t === 0) s *= 0.5;                           // never played
  if (v.current) s *= 1.3;                                       // stay put unless clearly better
  return s;
}

function run(frame, code) {
  return frame.executeJavaScript(code).catch(() => null);
}

// Finds the <iframe> element in parent that holds child, and tags it
// data-mv-cand="f". Cross-origin safe: child posts a message, and parent
// matches event.source against each iframe's contentWindow.
async function tagChildFrame(parent, child) {
  const tok = Math.random().toString(36).slice(2);
  await run(parent, `(() => {
    window.__mvWait = window.__mvWait || {};
    window.__mvWait['${tok}'] = new Promise(res => {
      const h = e => {
        if (!e.data || e.data.__mv !== '${tok}') return;
        removeEventListener('message', h, true);
        document.querySelectorAll('[data-mv-cand="f"]').forEach(x => x.removeAttribute('data-mv-cand'));
        const f = [...document.querySelectorAll('iframe,frame')].find(x => x.contentWindow === e.source);
        if (f) f.setAttribute('data-mv-cand', 'f');
        res(!!f);
      };
      addEventListener('message', h, true);
      setTimeout(() => { removeEventListener('message', h, true); res(false); }, 2000);
    });
    return true;
  })()`);
  await run(child, `parent.postMessage({ __mv: '${tok}' }, '*'), true`);
  const ok = await run(parent, `(async () => {
    const r = await window.__mvWait['${tok}']; delete window.__mvWait['${tok}']; return r;
  })()`);
  return !!ok;
}

// Scores every video in every frame and returns the likely main one
async function pickBest(frames) {
  const probes = await Promise.all(frames.map(f => run(f, PROBE)));
  let best = null;
  probes.forEach((p, k) => {
    if (!p) return;
    const frame = frames[k];
    for (const v of p.videos) {
      const s = score(v, frame, p.vw * p.vh);
      if (s > 0 && (!best || s > best.s)) best = { s, frame, v };
    }
  });
  return best;
}

const busy = new Set();

async function fill(id, on) {
  if (busy.has(id)) return 'busy';
  const wc = webContents.fromId(id);
  if (!wc || wc.isDestroyed() || wc.getType() !== 'webview') return 'no page';
  busy.add(id);
  try {
    const frames = wc.mainFrame.framesInSubtree.filter(f => !f.detached);
    if (!on) { await Promise.all(frames.map(f => run(f, CLEAR))); return 'off'; }

    const best = await pickBest(frames);
    if (!best) return 'no video';
    if (best.v.current) {   // already filled with the right video
      await run(best.frame, SHOW_CONTROLS);   // sites sometimes switch them back off
      return 'on';
    }

    // Fill the video in its own frame, then make each frame above it
    // fill with the iframe that leads down to it
    const chain = new Set([best.frame]);
    if (!await run(best.frame, applyScript(`video[data-mv-cand="${best.v.i}"]`))) return 'failed';
    await run(best.frame, SHOW_CONTROLS);
    for (let child = best.frame, parent = child.parent; parent; child = parent, parent = parent.parent) {
      chain.add(parent);
      if (!await tagChildFrame(parent, child)) return 'failed';
      if (!await run(parent, applyScript('[data-mv-cand="f"]'))) return 'failed';
    }
    // Undo any earlier Fill in frames that are no longer on the path
    await Promise.all(frames.filter(f => !chain.has(f)).map(f => run(f, CLEAR)));
    return 'on';
  } finally {
    busy.delete(id);
  }
}

// --- Player controls ----------------------------------------------------------

// Runs a play/pause/volume action on the video and reports its state
function controlScript(sel, action, value) {
  return `(async (sel, action, value) => {
    const v = document.querySelector(sel);
    if (!v) return null;
    if (action === 'toggle') {
      if (v.paused || v.ended) { try { await v.play(); } catch (e) {} } else v.pause();
    } else if (action === 'play') {
      if (v.paused || v.ended) { try { await v.play(); } catch (e) {} }
    } else if (action === 'volume') {
      v.volume = Math.max(0, Math.min(1, value));
      v.muted = value === 0;
    } else if (action === 'unmute') {
      // Sites often autoplay muted; the cell's speaker button should give sound
      v.muted = false;
      if (v.volume === 0) v.volume = 1;
    }
    return { paused: v.paused || v.ended, volume: v.muted ? 0 : v.volume };
  })(${JSON.stringify(sel)}, ${JSON.stringify(action)}, ${JSON.stringify(value ?? null)})`;
}

// action: 'state' | 'toggle' | 'play' | 'volume' (value 0..1) | 'unmute'
// Acts on the video Fill picked, or on the likely main video if Fill is off.
async function control(id, action, value) {
  const wc = webContents.fromId(id);
  if (!wc || wc.isDestroyed() || wc.getType() !== 'webview') return null;
  const frames = wc.mainFrame.framesInSubtree.filter(f => !f.detached);
  const marked = await Promise.all(frames.map(f => run(f, `!!document.querySelector('video[data-mv]')`)));
  let frame, sel;
  const k = marked.indexOf(true);
  if (k >= 0) { frame = frames[k]; sel = 'video[data-mv]'; }
  else {
    const best = await pickBest(frames);
    if (!best) return null;
    frame = best.frame; sel = `video[data-mv-cand="${best.v.i}"]`;
  }
  return run(frame, controlScript(sel, action, value));
}

module.exports = { fill, control };
