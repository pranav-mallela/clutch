// Ad blocker for the cells, using Ghostery's open-source engine with the
// EasyList / EasyPrivacy based "ads and tracking" lists.
// Blocks ad and tracker requests, and hides ad slots on pages.

const { app, session, ipcMain, webFrameMain } = require('electron');
const { parse: parseUrl } = require('tldts-experimental');
const fs = require('fs');
const path = require('path');
const { ElectronBlocker } = require('@ghostery/adblocker-electron');

const MAX_LIST_AGE = 7 * 24 * 3600 * 1000;   // refresh the filter lists weekly

let ses, blocker = null, enabled = false, blocked = 0;
const listeners = new Set();
const file = name => path.join(app.getPath('userData'), name);

function readSetting() {
  try { return JSON.parse(fs.readFileSync(file('adblock.json'), 'utf8')).enabled !== false; }
  catch { return true; }   // on by default
}
function writeSetting(on) {
  try { fs.writeFileSync(file('adblock.json'), JSON.stringify({ enabled: on })); } catch {}
}

// The library expects session.registerPreloadScript (Electron 35+).
// Electron 33 has setPreloads instead, which does the same for page frames.
function shim(s) {
  if (s.registerPreloadScript) return;
  s.registerPreloadScript = ({ filePath }) => {
    if (!s.getPreloads().includes(filePath)) s.setPreloads([...s.getPreloads(), filePath]);
    return filePath;
  };
  s.unregisterPreloadScript = id => s.setPreloads(s.getPreloads().filter(p => p !== id));
}

async function loadEngine() {
  const cache = file('adblock-engine.bin');
  try {
    if (Date.now() - fs.statSync(cache).mtimeMs > MAX_LIST_AGE) fs.unlinkSync(cache);
  } catch {}
  return ElectronBlocker.fromPrebuiltAdsAndTracking(fetch, {
    path: cache,
    read: fs.promises.readFile,
    write: fs.promises.writeFile,
  });
}

function setEnabled(on) {
  enabled = !!on;
  writeSetting(enabled);
  if (!blocker) return enabled;
  const active = blocker.isBlockingEnabled(ses);
  if (enabled && !active) blocker.enableBlockingInSession(ses);
  if (!enabled && active) blocker.disableBlockingInSession(ses);
  return enabled;
}

// --- Hiding ad slots inside iframes ------------------------------------------
// The library's page script only runs in each cell's top page. For iframes we
// read the frame's class/id names from here, ask the engine which hiding rules
// match, and add them to the frame as a <style>. Ad slots often appear late, so
// each frame is checked again a few seconds after it loads.

const FEATURES = `(() => {
  const classes = new Set(), ids = new Set(), hrefs = new Set();
  for (const e of document.querySelectorAll('[class],[id],a[href]')) {
    for (const c of e.classList) classes.add(c);
    if (e.id) ids.add(e.id);
    if (e.tagName === 'A' && e.href) hrefs.add(e.href);
    if (classes.size > 5000) break;
  }
  return { url: location.href, first: !window.__mvCosmetics,
    classes: [...classes], ids: [...ids], hrefs: [...hrefs].slice(0, 500) };
})()`;

function injectStyle(css) {
  return `((css) => {
    window.__mvCosmetics = true;
    if (!css) return true;
    const st = document.createElement('style');
    st.className = '__mv_cosmetics';
    st.textContent = css;
    (document.head || document.documentElement).appendChild(st);
    return true;
  })(${JSON.stringify(css)})`;
}

async function hideInFrame(frame) {
  if (!enabled || !blocker || !frame || frame.detached || frame === frame.top) return;
  let f;
  try { f = await frame.executeJavaScript(FEATURES); } catch { return; }
  if (!f || !/^https?:/.test(f.url)) return;
  const { hostname = '', domain = '' } = parseUrl(f.url);
  const { active, styles, scripts } = blocker.getCosmeticsFilters({
    url: f.url, hostname: hostname || '', domain: domain || '',
    classes: f.classes, ids: f.ids, hrefs: f.hrefs,
    // Site-wide rules and scripts only once per page; DOM-based rules every time
    getBaseRules: f.first, getInjectionRules: f.first, getRulesFromHostname: f.first,
    getExtendedRules: false, getRulesFromDOM: true,
  });
  if (active === false) return;
  try {
    await frame.executeJavaScript(injectStyle(styles));
    if (f.first) for (const js of scripts) await frame.executeJavaScript(js).catch(() => {});
  } catch {}
}

function watchFrames(wc) {
  wc.on('did-frame-finish-load', (e, isMainFrame, processId, routingId) => {
    if (isMainFrame) return;
    const frame = webFrameMain.fromId(processId, routingId);
    hideInFrame(frame);
    for (const t of [3000, 10000]) setTimeout(() => hideInFrame(frame), t);
  });
}

function notify() {
  for (const wc of listeners) {
    if (wc.isDestroyed()) listeners.delete(wc);
    else wc.send('mv-adblock-count', blocked);
  }
}

// Call before any cell loads, so the first page is already filtered
async function init(partition) {
  ses = session.fromPartition(partition);
  shim(ses);
  enabled = readSetting();
  try {
    // Don't hold the window up for long if the lists can't be downloaded
    blocker = await Promise.race([
      loadEngine(),
      new Promise((_, rej) => setTimeout(() => rej(new Error('timed out')), 15000)),
    ]);
  } catch (e) {
    console.error('Ad blocker unavailable:', e.message);
    return;
  }
  let pending = false;
  blocker.on('request-blocked', () => {
    blocked++;
    if (!pending) { pending = true; setTimeout(() => { pending = false; notify(); }, 500); }
  });
  app.on('web-contents-created', (e, wc) => { if (wc.session === ses) watchFrames(wc); });
  setEnabled(enabled);
}

ipcMain.handle('mv-adblock-get', e => {
  listeners.add(e.sender);
  return { enabled, available: !!blocker, blocked };
});
ipcMain.handle('mv-adblock-set', (e, on) => setEnabled(on));

module.exports = { init };
