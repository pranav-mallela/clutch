// Gives the grid page one narrow call into the main process: Fill a cell
const { ipcRenderer } = require('electron');
window.mvControl = (webContentsId, action, value) => ipcRenderer.invoke('mv-control', webContentsId, action, value);
window.mvEvents = {
  onActivity: fn => ipcRenderer.on('mv-activity', (e, a) => fn(a)),
  onKey: fn => ipcRenderer.on('mv-key', (e, k) => fn(k)),
  chrome: (visible, drawer) => ipcRenderer.send('mv-chrome', { visible, drawer }),
};
window.mvGames = opts => ipcRenderer.invoke('mv-games', opts);
window.mvBreaks = ids => ipcRenderer.invoke('mv-breaks', ids);
window.mvLook = (webContentsId, kind, part) => ipcRenderer.invoke('mv-look', webContentsId, kind, part);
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
window.mvRemote = {
  publish: state => ipcRenderer.send('mv-remote-state', state),   // what the phone shows
  onCommand: fn => ipcRenderer.on('mv-remote-cmd', (e, cmd) => fn(cmd)),
  onInfo: fn => ipcRenderer.on('mv-remote-info', (e, info) => fn(info)),
  info: () => ipcRenderer.invoke('mv-remote-info'),
  set: on => ipcRenderer.invoke('mv-remote-set', on),
  newCode: () => ipcRenderer.invoke('mv-remote-newcode'),
  forget: () => ipcRenderer.invoke('mv-remote-forget'),
};
