// Keeps the desktop app up to date from this repo's GitHub releases.
//
// - Windows installer (Setup .exe) and Linux AppImage: new versions download in
//   the background; when one is ready the player can restart into it (or it
//   installs the next time they quit).
// - Windows portable .exe and Mac: these can't replace themselves, so the app
//   says when a new version is out and opens the download page.
const { app, dialog, shell, net, BrowserWindow } = require('electron');

const OWNER = 'alexanderle00-crypto';
const REPO = 'skyfall-maces';
const RELEASES = `https://github.com/${OWNER}/${REPO}/releases/latest`;
const CHECK_EVERY_MS = 2 * 60 * 60 * 1000; // every 2 hours while open

function canSelfUpdate() {
  if (process.platform === 'win32') return !process.env.PORTABLE_EXECUTABLE_DIR;
  if (process.platform === 'linux') return Boolean(process.env.APPIMAGE);
  return false; // Mac builds are unsigned, and macOS only installs signed updates
}

// true when version a is newer than b ("1.0.12" vs "1.0.9")
function newer(a, b) {
  const pa = String(a).replace(/^v/, '').split('.').map((n) => parseInt(n, 10) || 0);
  const pb = String(b).replace(/^v/, '').split('.').map((n) => parseInt(n, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    if ((pa[i] || 0) !== (pb[i] || 0)) return (pa[i] || 0) > (pb[i] || 0);
  }
  return false;
}

function parentWindow() {
  return BrowserWindow.getFocusedWindow() || BrowserWindow.getAllWindows()[0] || null;
}

function startAutoUpdate() {
  const { autoUpdater } = require('electron-updater');
  autoUpdater.logger = console;
  autoUpdater.autoDownload = true;
  autoUpdater.autoInstallOnAppQuit = true;
  let asked = '';
  autoUpdater.on('error', (err) => console.warn('[update]', err && err.message));
  autoUpdater.on('update-downloaded', async (info) => {
    if (asked === info.version) return;
    asked = info.version;
    const { response } = await dialog.showMessageBox(parentWindow(), {
      type: 'info',
      buttons: ['Restart now', 'Later'],
      defaultId: 0,
      cancelId: 1,
      title: 'Update ready',
      message: `Skyfall maces ${info.version} is ready.`,
      detail: 'Restart now to play the new version. If you choose Later, it installs when you close the game.',
    });
    if (response === 0) setImmediate(() => autoUpdater.quitAndInstall());
  });
  const check = () => autoUpdater.checkForUpdates().catch((err) => console.warn('[update]', err && err.message));
  check();
  setInterval(check, CHECK_EVERY_MS);
}

function startNotifyOnly() {
  let told = '';
  const check = async () => {
    try {
      const res = await net.fetch(`https://api.github.com/repos/${OWNER}/${REPO}/releases/latest`, {
        headers: { Accept: 'application/vnd.github+json', 'User-Agent': 'skyfall-maces-app' },
      });
      if (!res.ok) return;
      const rel = await res.json();
      const latest = String(rel.tag_name || '').replace(/^v/, '');
      if (!latest || told === latest || !newer(latest, app.getVersion())) return;
      told = latest;
      const { response } = await dialog.showMessageBox(parentWindow(), {
        type: 'info',
        buttons: ['Download', 'Later'],
        defaultId: 0,
        cancelId: 1,
        title: 'New version',
        message: `Skyfall maces ${latest} is out. You have ${app.getVersion()}.`,
        detail:
          process.platform === 'win32'
            ? 'This copy is the portable .exe, which can\'t update itself. Download the new one, or get the Setup .exe to update automatically from now on.'
            : 'Download the new version from GitHub.',
      });
      if (response === 0) shell.openExternal(rel.html_url || RELEASES);
    } catch (err) {
      console.warn('[update]', err && err.message);
    }
  };
  check();
  setInterval(check, CHECK_EVERY_MS);
}

function setupUpdates() {
  if (!app.isPackaged) return; // `npm start` while developing
  if (canSelfUpdate()) startAutoUpdate();
  else startNotifyOnly();
}

module.exports = { setupUpdates, newer };
