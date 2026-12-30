const { app, BrowserWindow, ipcMain, webContents, screen } = require('electron');
const path = require('path');
const { fill, control } = require('./fill');
const { gameBreaks } = require('./breaks');
const players = require('./players');
const adblock = require('./adblock');
const remote = require('./remote');
const { todaysGames, getSettings, writeConfig, getLeagueLogo } = require('./games');

// The app is called Clutch. Keep using the data folder from when it was "multiview",
// so saved layout, site sign-ins and ad-blocker lists carry over.
app.setName('Clutch');
app.setPath('userData', process.env.MV_USERDATA || path.join(app.getPath('appData'), 'multiview'));

// Let videos autoplay without a click
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');

function createWindow() {
  const win = new BrowserWindow({
    width: 1600,
    height: 900,
    title: 'Clutch',
    icon: path.join(__dirname, 'build', 'icon.png'),
    backgroundColor: '#000000',
    autoHideMenuBar: true,
    titleBarStyle: 'hiddenInset',      // no title bar: the game fills the window
    trafficLightPosition: { x: 18, y: 18 },
    webPreferences: {
      webviewTag: true,
      contextIsolation: false,
      preload: path.join(__dirname, 'preload.js'),
      nodeIntegration: false
    }
  });
  win.loadFile('index.html');
  if (process.platform === 'darwin') win.setWindowButtonVisibility(false);   // shown with the controls
  return win;
}

// Cells are separate pages, so the grid page never sees the pointer or keys while
// they are over a game. Pass on what it needs: pointer activity (to show the
// controls), clicks (to close panels) and the app's own shortcuts.
const SHORTCUT = i => (i.meta || i.control) && ['k', ','].includes(i.key.toLowerCase());
app.on('web-contents-created', (e, wc) => {
  if (wc.getType() !== 'webview') return;
  let last = 0;
  wc.on('input-event', (ev, input) => {
    const host = wc.hostWebContents;
    if (!host || host.isDestroyed()) return;
    const t = input.type;
    if (t === 'mouseDown') host.send('mv-activity', { id: wc.id, kind: 'down' });
    else if (t === 'mouseMove' || t === 'mouseWheel') {
      const now = Date.now();
      if (now - last < 120) return;   // a few updates a second is plenty
      last = now;
      // Mouse events here carry no position, so read the cursor and make it window-relative
      const win = BrowserWindow.fromWebContents(host), p = screen.getCursorScreenPoint();
      const b = win ? win.getContentBounds() : { x: 0, y: 0 };
      host.send('mv-activity', { id: wc.id, kind: 'move', x: p.x - b.x, y: p.y - b.y });
    }
  });
  wc.on('before-input-event', (ev, input) => {
    if (input.type !== 'keyDown') return;
    if (SHORTCUT(input) || input.key === 'Escape') {
      const host = wc.hostWebContents;
      if (host && !host.isDestroyed()) host.send('mv-key', { key: input.key, meta: input.meta || input.control });
      if (SHORTCUT(input)) ev.preventDefault();
    }
  });
});
// Window buttons (macOS) appear only with the controls, like QuickTime. With the
// games drawer open they move inside its top-left corner, on a row of their own.
const BUTTONS_CORNER = { x: 18, y: 18 }, BUTTONS_IN_DRAWER = { x: 36, y: 36 };
ipcMain.on('mv-chrome', (e, opts) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  if (!win || process.platform !== 'darwin') return;
  const { visible, drawer } = typeof opts === 'object' && opts ? opts : { visible: opts };
  win.setWindowButtonPosition(drawer ? BUTTONS_IN_DRAWER : BUTTONS_CORNER);
  win.setWindowButtonVisibility(!!visible);
});

// Fill requests from the grid page. Only act on cells (webviews) of our own window.
ipcMain.handle('mv-fill', (e, id, on) => {
  const wc = webContents.fromId(id);
  if (!wc || wc.hostWebContents !== e.sender) return 'no page';
  return fill(id, !!on);
});
// Today's NBA games, with links built from config.json
ipcMain.handle('mv-games', async (e, opts) => {
  try { const games = await todaysGames({ all: !!(opts && opts.all) }); return { games, leagueLogo: getLeagueLogo() }; }
  catch (e) { return { error: e.message }; }
});
// Breaks in the games on screen, to tell you when one restarts
ipcMain.handle('mv-breaks', (e, ids) =>
  gameBreaks((Array.isArray(ids) ? ids : []).filter(id => /^\d+$/.test(id)).slice(0, 36)));
// People (kind 'P') or text ('T') in part of a cell's picture (its own page only, without the
// windows over it). part: { x, y, width, height } in the cell's points. { found } as fractions
// of that part, { found: null } if this look failed, or { error } if it can't work on this Mac.
ipcMain.handle('mv-look', async (e, id, kind, part) => {
  const wc = webContents.fromId(id);
  if (!wc || wc.hostWebContents !== e.sender || !['P', 'T'].includes(kind)) return { found: null };
  const rect = Object.fromEntries(['x', 'y', 'width', 'height'].map(k => [k, Math.round(+(part || {})[k]) || 0]));
  if (rect.width < 50 || rect.height < 50) return { found: null };
  const img = await wc.capturePage(rect).catch(() => null);
  if (!img || img.isEmpty()) return { found: null };
  const small = img.getSize().height > 900 ? img.resize({ height: 900 }) : img;
  try { return { found: await players.find(kind, small.toJPEG(80), app.getPath('userData')) }; }
  catch (err) { return { error: err.message }; }
});
app.on('will-quit', players.stop);
// Settings panel: read and save config.json
ipcMain.handle('mv-settings-get', () => {
  try { return getSettings(); } catch (e) { return { error: e.message }; }
});
ipcMain.handle('mv-settings-set', (e, updates) => {
  try { return { saved: writeConfig(updates || {}) }; } catch (err) { return { error: err.message }; }
});
ipcMain.handle('mv-control', (e, id, action, value) => {
  const wc = webContents.fromId(id);
  if (!wc || wc.hostWebContents !== e.sender) return null;
  if (!['state', 'toggle', 'play', 'volume', 'unmute'].includes(action)) return null;
  return control(id, action, typeof value === 'number' ? value : undefined);
});

// Clutch's one window. Closing it leaves Clutch running (on a Mac), so the phone
// remote and the Dock can open it again.
let mainWin = null;
// fullScreen: opened from the phone remote, where you're watching from the couch
function showWindow(fullScreen) {
  if (mainWin && !mainWin.isDestroyed()) {
    if (mainWin.isMinimized()) mainWin.restore();
    mainWin.show();
    mainWin.focus();
    if (fullScreen) mainWin.setFullScreen(true);
  } else {
    mainWin = createWindow();
    remote.setHost(mainWin.webContents);   // the remote talks to the new window
    if (fullScreen) {
      const win = mainWin;
      win.once('ready-to-show', () => { if (!win.isDestroyed()) win.setFullScreen(true); });
    }
  }
  if (process.platform === 'darwin') app.focus({ steal: true });   // to the front, even from the phone
}
function closeWindow() {
  if (mainWin && !mainWin.isDestroyed()) mainWin.close();
}

app.whenReady().then(async () => {
  if (process.platform === 'darwin' && app.dock) {   // Dock icon when run with `npm start`
    try { app.dock.setIcon(path.join(__dirname, 'build', 'icon.png')); } catch {}
  }
  await adblock.init('persist:multiview');   // same session the cells use
  mainWin = createWindow();
  remote.init(mainWin.webContents, { openWindow: () => showWindow(true), closeWindow });   // phone remote (see remote.js)
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) showWindow(false);
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
