const { app, BrowserWindow, Menu } = require('electron');
const path = require('path');
// папка сохранений прежняя, чтобы прогресс не пропал после переименования
app.setPath('userData', path.join(app.getPath('appData'), 'Rubezh'));
app.whenReady().then(() => {
  Menu.setApplicationMenu(null);
  const w = new BrowserWindow({ width: 1280, height: 720, fullscreen: true, backgroundColor: '#000000' });
  w.loadFile('index.html');
  w.webContents.on('before-input-event', (e, i) => { if (i.type === 'keyDown' && i.key === 'F11') w.setFullScreen(!w.isFullScreen()); });
});
app.on('window-all-closed', () => app.quit());
