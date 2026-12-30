// Remote control: lets your phone pick games and switch the sound in Clutch.
//
// Clutch serves a small remote page and API on your home network. A phone has to
// pair first, with a 6-digit code shown in Clutch's settings; after that it holds a
// token. The phone can only ask for things the Mac's own controls do (open one of
// tonight's games, listen to one, change the view or layout, mute), never open an
// arbitrary web address.

const http = require('http');
const crypto = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { app, ipcMain } = require('electron');
const { spawn } = require('child_process');
const QRCode = require('qrcode');

const PORT = +process.env.MV_REMOTE_PORT || 8787;
const PAGE_DIR = path.join(__dirname, 'remote');
const ACTIONS = new Set(['open', 'listen', 'close', 'view', 'layout', 'muteAll', 'unmute', 'volume', 'window']);
const LAYOUTS = new Set(['1', '2s', '2g', '3s', '3g', '4s', '4g']);

let host = null;            // the grid page's webContents (null while Clutch's window is closed)
let hooks = {};             // openWindow / closeWindow, from main.js
let server = null;
let bonjour = null;         // dns-sd process announcing Clutch to the iPhone app
let latest = null;          // last state the grid page published
const streams = new Set();  // open /api/events connections
let code = newCode();
let failures = [], lockedUntil = 0;

// --- Paired phones (tokens are kept as hashes) -----------------------------
const storeFile = () => path.join(app.getPath('userData'), 'remote.json');
function load() {
  try { return { enabled: true, devices: [], ...JSON.parse(fs.readFileSync(storeFile(), 'utf8')) }; }
  catch { return { enabled: true, devices: [] }; }
}
let store = null;
function persist() { try { fs.writeFileSync(storeFile(), JSON.stringify(store, null, 2)); } catch {} }
const hash = t => crypto.createHash('sha256').update(t).digest('hex');
function newCode() { return String(crypto.randomInt(0, 1e6)).padStart(6, '0'); }

function authorized(req, url) {
  const h = req.headers.authorization || '';
  const t = h.startsWith('Bearer ') ? h.slice(7) : url.searchParams.get('t') || '';
  if (!t) return null;
  const d = store.devices.find(d => crypto.timingSafeEqual(Buffer.from(d.hash), Buffer.from(hash(t))));
  if (d) d.seen = Date.now();
  return d || null;
}

// --- Addresses the phone can use ---------------------------------------------
function addresses() {
  const out = [];
  const local = (os.hostname() || '').replace(/\.local$/, '');
  if (local) out.push(`http://${local}.local:${PORT}`);
  for (const list of Object.values(os.networkInterfaces()))
    for (const a of list || [])
      if (a.family === 'IPv4' && !a.internal && !a.address.startsWith('169.254.')) out.push(`http://${a.address}:${PORT}`);
  return out;
}

// --- HTTP ---------------------------------------------------------------------
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css',
  '.png': 'image/png', '.webmanifest': 'application/manifest+json', '.svg': 'image/svg+xml' };
const STATIC = {
  '/': 'index.html', '/index.html': 'index.html', '/manifest.webmanifest': 'manifest.webmanifest',
};

function send(res, status, body, type = 'application/json') {
  res.writeHead(status, { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(typeof body === 'string' || Buffer.isBuffer(body) ? body : JSON.stringify(body));
}
function readJson(req) {
  return new Promise(resolve => {
    let data = '';
    req.on('data', ch => { data += ch; if (data.length > 4096) { req.destroy(); resolve(null); } });
    req.on('end', () => { try { resolve(JSON.parse(data || '{}')); } catch { resolve(null); } });
  });
}

async function handle(req, res) {
  const url = new URL(req.url, 'http://x');
  const p = url.pathname;
  if (!store.enabled) return send(res, 503, { error: 'Remote control is turned off in Clutch' });

  // The remote page itself and its icon (no data in them)
  if (req.method === 'GET' && STATIC[p]) {
    const f = path.join(PAGE_DIR, STATIC[p]);
    return send(res, 200, fs.readFileSync(f), TYPES[path.extname(f)]);
  }
  if (req.method === 'GET' && (p === '/icon.png' || p === '/apple-touch-icon.png'))
    return send(res, 200, fs.readFileSync(path.join(__dirname, 'build', 'icon.png')), 'image/png');

  // Pairing: the 6-digit code shown in Clutch's settings
  if (req.method === 'POST' && p === '/api/pair') {
    const now = Date.now();
    if (now < lockedUntil) return send(res, 429, { error: 'Too many tries. Wait a minute, then try again.' });
    // One phone at a time: another can pair only once this one is unpaired
    if (store.devices.length) {
      return send(res, 409, { error: `Clutch is already paired with ${store.devices[0].name}. Unpair it first, on that phone or in Clutch’s settings.` });
    }
    const body = await readJson(req);
    if (!body || String(body.code || '').trim() !== code) {
      failures = failures.filter(t => now - t < 60000).concat(now);
      if (failures.length >= 5) { lockedUntil = now + 60000; failures = []; }
      return send(res, 403, { error: 'That code doesn’t match. Check the code in Clutch’s settings.' });
    }
    const token = crypto.randomBytes(32).toString('base64url');
    const name = String(body.name || 'Phone').slice(0, 40);
    store.devices.push({ hash: hash(token), name, added: now, seen: now });
    persist();
    code = newCode();   // a code works once
    notifyHost();
    return send(res, 200, { token });
  }

  // Everything else needs a paired phone
  const device = authorized(req, url);
  if (!device) return send(res, 401, { error: 'Not paired' });

  if (req.method === 'POST' && p === '/api/unpair') {   // the phone signs itself out, so another can pair
    store.devices = store.devices.filter(d => d !== device); persist();
    code = newCode();
    send(res, 200, { ok: true });
    for (const s of streams) s.end();
    streams.clear();
    notifyHost();
    return;
  }

  if (req.method === 'GET' && p === '/api/state') return send(res, 200, current());

  if (req.method === 'GET' && p === '/api/events') {   // live updates (server-sent events)
    res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store', Connection: 'keep-alive' });
    res.write(`data: ${JSON.stringify(current())}\n\n`);
    streams.add(res);
    const ping = setInterval(() => res.write(': ping\n\n'), 15000);
    req.on('close', () => { clearInterval(ping); streams.delete(res); });
    return;
  }

  if (req.method === 'POST' && p === '/api/cmd') {
    const cmd = await readJson(req);
    if (!cmd || !ACTIONS.has(cmd.action)) return send(res, 400, { error: 'Unknown action' });
    // Open or close Clutch's window on the Mac. Closing leaves Clutch running, so the
    // phone can open it again; quitting (Cmd-Q) stops the remote too.
    if (cmd.action === 'window') {
      if (cmd.open === true) hooks.openWindow && hooks.openWindow();
      else if (cmd.open === false) hooks.closeWindow && hooks.closeWindow();
      else return send(res, 400, { error: 'Unknown action' });
      return send(res, 200, { ok: true });
    }
    const clean = { action: cmd.action };
    if (cmd.espnId != null) clean.espnId = String(cmd.espnId).slice(0, 20);
    if (cmd.action === 'view') clean.view = cmd.view === 'gallery' ? 'gallery' : 'speaker';
    if (cmd.action === 'layout') {
      if (!LAYOUTS.has(cmd.layout)) return send(res, 400, { error: 'Unknown layout' });
      clean.layout = cmd.layout;
    }
    if (cmd.action === 'volume') {   // 0 to 100
      if (typeof cmd.value !== 'number' || !isFinite(cmd.value)) return send(res, 400, { error: 'Unknown volume' });
      clean.value = Math.round(Math.max(0, Math.min(100, cmd.value)));
    }
    if (!windowOpen()) return send(res, 503, { error: 'Clutch’s window is closed on your Mac' });
    host.send('mv-remote-cmd', clean);
    return send(res, 200, { ok: true });
  }
  send(res, 404, { error: 'Not found' });
}

// Announce Clutch on the local network (Bonjour, _clutch._tcp) so the iPhone app
// finds it without typing an address. Uses macOS's built-in dns-sd tool.
function serviceName() {
  if (process.env.MV_REMOTE_NAME) return process.env.MV_REMOTE_NAME;
  const host = (os.hostname() || 'Mac').replace(/\.local$/, '').replace(/-/g, ' ');
  return `Clutch on ${host}`.slice(0, 60);
}
function announce() {
  if (bonjour || process.platform !== 'darwin') return;
  try {
    bonjour = spawn('/usr/bin/dns-sd', ['-R', serviceName(), '_clutch._tcp', 'local', String(PORT), 'v=1'], { stdio: 'ignore' });
    bonjour.on('exit', () => { bonjour = null; });
    bonjour.on('error', () => { bonjour = null; });
  } catch { bonjour = null; }
}
function unannounce() { if (bonjour) { bonjour.kill(); bonjour = null; } }

function start() {
  if (server) return;
  server = http.createServer((req, res) => handle(req, res).catch(() => send(res, 500, { error: 'Something went wrong' })));
  server.on('error', err => { console.error('Remote control:', err.message); server = null; unannounce(); notifyHost(err.message); });
  server.listen(PORT, '0.0.0.0', announce);
}
function stop() {
  unannounce();
  for (const s of streams) s.end();
  streams.clear();
  if (server) server.close();
  server = null;
}

// --- Talking to the grid page ------------------------------------------------
const windowOpen = () => !!host && !host.isDestroyed();
// What the phone sees: the grid page's last state, and whether the window is open.
// With it closed, nothing is on screen.
function current() {
  const s = latest || { games: [], cells: [] };
  const mac = serviceName().replace(/^Clutch on /, '');
  return windowOpen() ? { ...s, windowOpen: true, mac } : { ...s, cells: [], windowOpen: false, mac };
}
function broadcast() {
  const msg = `data: ${JSON.stringify(current())}\n\n`;
  for (const r of streams) r.write(msg);
}
// The grid page in Clutch's window, or null once the window closes
function setHost(webContents) {
  host = webContents || null;
  if (host) host.once('destroyed', () => { if (host === webContents) setHost(null); });
  broadcast();
}
async function info(error) {
  const urls = addresses();
  const pairUrl = urls[1] || urls[0];   // a numeric address works even where .local names don't
  return {
    enabled: store.enabled, running: !!server, error: error || null, code, urls, port: PORT,
    pairUrl: pairUrl ? `${pairUrl}/?code=${code}` : null,
    qr: pairUrl ? await QRCode.toDataURL(`${pairUrl}/?code=${code}`, { margin: 1, width: 240, color: { dark: '#000000', light: '#ffffff' } }) : null,
    devices: store.devices.map(d => ({ name: d.name, added: d.added, seen: d.seen })),
  };
}
async function notifyHost(error) {
  if (host && !host.isDestroyed()) host.send('mv-remote-info', await info(error));
}

function init(webContents, windowHooks) {
  hooks = windowHooks || {};
  store = load();
  setHost(webContents);
  if (store.enabled) start();
  app.on('will-quit', unannounce);

  ipcMain.on('mv-remote-state', (e, s) => {   // the grid page's current state, for the phone
    if (e.sender !== host) return;
    latest = s;
    broadcast();
  });
  ipcMain.handle('mv-remote-info', () => info());
  ipcMain.handle('mv-remote-set', async (e, on) => {
    store.enabled = !!on; persist();
    if (store.enabled) start(); else stop();
    return info();
  });
  ipcMain.handle('mv-remote-newcode', () => { code = newCode(); return info(); });
  ipcMain.handle('mv-remote-forget', () => {   // unpair the phone (and any from before the one-phone rule)
    store.devices = []; persist();
    code = newCode();
    for (const s of streams) s.end();
    streams.clear();
    return info();
  });
}

module.exports = { init, setHost };
