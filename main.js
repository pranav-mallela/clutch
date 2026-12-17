const { app, BrowserWindow, ipcMain, webContents } = require('electron');
const path = require('path');
const { fill, control } = require('./fill');
const adblock = require('./adblock');
const { todaysGames, getSettings, writeConfig } = require('./games');

// The app is called Clutch. Keep using the data folder from when it was "multiview",
// so saved layout, site sign-ins and ad-blocker lists carry over.
app.setName('Clutch');
app.setPath('userData', path.join(app.getPath('appData'), 'multiview'));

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
    webPreferences: {
      webviewTag: true,
      contextIsolation: false,
      preload: path.join(__dirname, 'preload.js'),
      nodeIntegration: false
    }
  });
  win.loadFile('index.html');
}

// Fill requests from the grid page. Only act on cells (webviews) of our own window.
ipcMain.handle('mv-fill', (e, id, on) => {
  const wc = webContents.fromId(id);
  if (!wc || wc.hostWebContents !== e.sender) return 'no page';
  return fill(id, !!on);
});
// Today's NBA games, with links built from config.json
ipcMain.handle('mv-games', async (e, opts) => {
  try { return { games: await todaysGames({ all: !!(opts && opts.all) }) }; }
  catch (e) { return { error: e.message }; }
});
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

app.whenReady().then(async () => {
  if (process.platform === 'darwin' && app.dock) {   // Dock icon when run with `npm start`
    try { app.dock.setIcon(path.join(__dirname, 'build', 'icon.png')); } catch {}
  }
  await adblock.init('persist:multiview');   // same session the cells use
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
