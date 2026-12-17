// Gives the grid page one narrow call into the main process: Fill a cell
const { ipcRenderer } = require('electron');
window.mvControl = (webContentsId, action, value) => ipcRenderer.invoke('mv-control', webContentsId, action, value);
window.mvGames = opts => ipcRenderer.invoke('mv-games', opts);
window.mvFill = (webContentsId, on) => ipcRenderer.invoke('mv-fill', webContentsId, on);
window.mvAdblock = {
  get: () => ipcRenderer.invoke('mv-adblock-get'),
  set: on => ipcRenderer.invoke('mv-adblock-set', on),
  onCount: fn => ipcRenderer.on('mv-adblock-count', (e, n) => fn(n)),
};
window.mvSettings = {
  get: () => ipcRenderer.invoke('mv-settings-get'),
  set: updates => ipcRenderer.invoke('mv-settings-set', updates),
};
