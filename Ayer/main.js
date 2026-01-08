const { app, BrowserWindow, ipcMain, dialog } = require("electron");
const path = require("path");
const dgram = require("dgram");
const os = require("os");
const fs = require("fs");
const p2p = require("./p2p");
const QRCode = require('qrcode');
const Jimp = require('jimp');
const jsQR = require('jsqr');
const http = require('http');
const crypto = require('crypto');

const activeShares = new Map(); // token -> { server, files }

const DISCOVERY_PORT = 5555;
const BROADCAST_ADDR = "255.255.255.255";
const APP_NAME = "AYER";

let mainWindow = null;
let discoverySocket = null;
let broadcaster = null;
let cleanupInterval = null;

// 🔥 device cache (persists across renderer reloads)
const devices = new Map();

/* ================= SETTINGS ================= */

const SETTINGS_NAME = 'settings.json';
let SETTINGS = null;

function settingsPath() {
  return path.join(app.getPath('userData'), SETTINGS_NAME);
}

function loadSettings() {
  try {
    const p = settingsPath();
    if (fs.existsSync(p)) {
      SETTINGS = JSON.parse(fs.readFileSync(p, 'utf8'));
    } else {
      SETTINGS = {
        deviceName: os.hostname(),
        storagePath: path.join(app.getPath('userData'), 'storage')
      };
      fs.writeFileSync(p, JSON.stringify(SETTINGS));
    }
  } catch {
    SETTINGS = {
      deviceName: os.hostname(),
      storagePath: path.join(app.getPath('userData'), 'storage')
    };
  }
  if (SETTINGS.storagePath) p2p.setStoragePath(SETTINGS.storagePath);
}

function saveSettings() {
  try { fs.writeFileSync(settingsPath(), JSON.stringify(SETTINGS)); } catch {}
}

/* ================= NETWORK ================= */

function getLocalIP() {
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const net of nets[name]) {
      if (net.family === "IPv4" && !net.internal) return net.address;
    }
  }
  return "127.0.0.1";
}

/* ================= WINDOW ================= */

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 800,
    height: 500,
    webPreferences: {
      preload: path.join(__dirname, "preload.js")
    }
  });

  mainWindow.loadFile(path.join(__dirname, "index.html"));
}

/* ================= DISCOVERY LISTENER ================= */
function startDiscoveryListener() {
  if (discoverySocket) return;

  discoverySocket = dgram.createSocket("udp4");

  discoverySocket.on("message", (msg, rinfo) => {
    try {
      console.log(
        "📡 DISCOVERY RECEIVED FROM",
        rinfo.address,
        rinfo.port,
        "->",
        msg.toString()
      );

      const json = JSON.parse(msg.toString());
      if (json.app !== APP_NAME) return;

      const key = `${rinfo.address}:${json.tcpPort}`;

      const device = {
        app: json.app,
        name: json.deviceName || json.hostname || rinfo.address,
        ip: json.ip || rinfo.address,
        tcpPort: json.tcpPort || p2p.TCP_PORT,
        hostname: json.hostname || "",
        lastSeen: Date.now()
      };

      const existed = devices.has(key);
      devices.set(key, device);

      mainWindow?.webContents.send("discovery:device", device);

      if (!existed) {
        console.log("✅ Device discovered:", device.ip);
      }
    } catch (e) {
      console.error("Discovery parse error:", e);
    }
  });

  // 🔥 BIND FIRST (explicit interface)
  discoverySocket.bind(DISCOVERY_PORT, "0.0.0.0", () => {
    try {
      discoverySocket.setBroadcast(true);
      console.log("📡 Discovery listener bound on 0.0.0.0:", DISCOVERY_PORT);
    } catch (e) {
      console.error("❌ setBroadcast failed:", e);
    }
  });

  cleanupInterval = setInterval(() => {
    const now = Date.now();
    for (const [key, dev] of devices.entries()) {
      if (now - dev.lastSeen > 15000) {
        devices.delete(key);
        mainWindow?.webContents.send("discovery:device-lost", dev);
      }
    }
  }, 5000);
}

/* ================= BROADCAST ================= */

function startReceiverBroadcast() {
  stopReceiverBroadcast(); // 🔥 ALWAYS restart

  broadcaster = dgram.createSocket("udp4");
  broadcaster.bind(() => {
    try { broadcaster.setBroadcast(true); } catch {}
  });

  const payload = () => JSON.stringify({
    app: APP_NAME,
    deviceName: SETTINGS?.deviceName || os.hostname(),
    hostname: os.hostname(),
    ip: getLocalIP(),
    tcpPort: p2p.TCP_PORT
  });

  broadcaster._timer = setInterval(() => {
    const buf = Buffer.from(payload());
    broadcaster.send(buf, 0, buf.length, DISCOVERY_PORT, BROADCAST_ADDR, (err) => {
      if (err) console.error('Broadcast send error:', err);
    });
  }, 2000);
}

function stopReceiverBroadcast() {
  if (!broadcaster) return;
  clearInterval(broadcaster._timer);
  try { broadcaster.close(); } catch {}
  broadcaster = null;
}

/* ================= IPC ================= */

ipcMain.handle("discovery:start-receiver", () => {
  startReceiverBroadcast();
  return true;
});

ipcMain.handle("discovery:stop-receiver", () => {
  stopReceiverBroadcast();
  return true;
});

ipcMain.handle("discovery:get-devices", () => {
  return Array.from(devices.values());
});

ipcMain.handle('get-qr-payload', () => {
  return JSON.stringify({
    app: APP_NAME,
    deviceName: SETTINGS?.deviceName || os.hostname(),
    hostname: os.hostname(),
    ip: getLocalIP(),
    tcpPort: p2p.TCP_PORT
  });
});

ipcMain.handle('get-local-ip', () => {
  return getLocalIP();
});

ipcMain.handle('get-qr-dataurl', async () => {
  try {
    const payload = JSON.stringify({
      app: APP_NAME,
      deviceName: SETTINGS?.deviceName || os.hostname(),
      hostname: os.hostname(),
      ip: getLocalIP(),
      tcpPort: p2p.TCP_PORT
    });
    const dataUrl = await QRCode.toDataURL(payload, { margin: 1, width: 300 });
    return dataUrl;
  } catch (e) {
    console.error('QR generation failed', e);
    return null;
  }
});

ipcMain.handle('payload-to-qr', async (_, payload) => {
  try {
    const dataUrl = await QRCode.toDataURL(payload, { margin: 1, width: 300 });
    return dataUrl;
  } catch (e) {
    console.error('QR generation failed', e);
    return null;
  }
});

ipcMain.handle('start-share', async (_, files) => {
  try {
    if (!Array.isArray(files) || files.length === 0) return { error: 'no files' };
    const token = crypto.randomBytes(8).toString('hex');
    const fileMap = files.map((p, i) => ({ path: p, name: require('path').basename(p), idx: i }));

    const server = http.createServer((req, res) => {
      try {
        const url = req.url || '';
        const parts = url.split('/').filter(Boolean);
        // expected /dl/<token>/<index>
        if (parts.length === 3 && parts[0] === 'dl' && parts[1] === token) {
          const idx = Number(parts[2]);
          const entry = fileMap.find(f => f.idx === idx);
          if (!entry) { res.writeHead(404); res.end('Not found'); return; }
          try {
            const stat = fs.statSync(entry.path);
            const total = stat.size;
            // notify renderer that a download is starting
            mainWindow?.webContents.send('transfer:event', { type: 'start', filename: entry.name, filesize: total, from: req.socket.remoteAddress });

            const stream = fs.createReadStream(entry.path);
            stream.on('data', chunk => {
              mainWindow?.webContents.send('transfer:progress', { filename: entry.name, bytes: chunk.length, total });
            });
            stream.on('end', () => {
              mainWindow?.webContents.send('transfer:event', { type: 'end', filename: entry.name });
            });
            stream.on('error', (e) => {
              mainWindow?.webContents.send('transfer:event', { type: 'error', filename: entry.name, error: String(e) });
            });

            res.writeHead(200, {
              'Content-Type': 'application/octet-stream',
              'Content-Disposition': `attachment; filename="${entry.name}"`
            });
            stream.pipe(res);
          } catch (e) {
            res.writeHead(500); res.end('Server error');
          }
        } else {
          res.writeHead(404); res.end('Not found');
        }
      } catch (e) { res.writeHead(500); res.end('Server error'); }
    });

    await new Promise((resolve, reject) => {
      server.listen(0, '0.0.0.0', () => resolve());
    });
    const addr = server.address();
    const port = addr && addr.port ? addr.port : null;
    if (!port) { server.close(); return { error: 'no port' }; }

    const host = getLocalIP();
    const filesMeta = fileMap.map(f => {
      let size = 0;
      try { size = fs.statSync(f.path).size; } catch (e) {}
      return { name: f.name, url: `http://${host}:${port}/dl/${token}/${f.idx}`, size };
    });

    // instrument server to emit transfer events while streaming
    // wrap existing request handler by replacing it below
    activeShares.set(token, { server, files: fileMap });
    console.log('start-share: active share started', { token, host, port, count: fileMap.length });

    const payload = JSON.stringify({ app: APP_NAME, type: 'http-share', host, port, files: filesMeta });
    const dataUrl = await QRCode.toDataURL(payload, { margin: 1, width: 300 });
    return { payload, dataUrl, token };
  } catch (e) {
    console.error('start-share error', e);
    return { error: e.message };
  }
});

ipcMain.handle('stop-share', async (_, token) => {
  try {
    const entry = activeShares.get(token);
    if (!entry) return { ok: false };
    try { entry.server.close(); } catch (e) {}
    activeShares.delete(token);
    return { ok: true };
  } catch (e) { return { ok: false, error: e.message }; }
});

ipcMain.handle('decode-qr', async (_, filePath) => {
  try {
    const image = await Jimp.read(filePath);
    const { data, width, height } = image.bitmap; // data is Buffer RGBA
    const uint8 = new Uint8ClampedArray(data);
    const code = jsQR(uint8, width, height);
    if (code && code.data) {
      console.log('decode-qr: decoded payload ->', code.data);
      return code.data;
    }
    console.log('decode-qr: no QR found in image');
    return null;
  } catch (e) {
    console.error('QR decode failed', e);
    return null;
  }
});

/* ================= FILE TRANSFER ================= */

ipcMain.handle("send-file", async (_, data) => {
  const files = Array.isArray(data.filePath) ? data.filePath : [data.filePath];
  for (const filePath of files) {
    await p2p.sendFile(data.ip, filePath, (event) => {
      mainWindow?.webContents.send("transfer:event", event);
    });
  }
  return true;
});

ipcMain.handle("receive-file", async () => {
  try {
  return p2p.receiveFile(
    meta => mainWindow?.webContents.send("transfer:event", meta),
    bytes => mainWindow?.webContents.send("transfer:progress", bytes)
  );}
  catch (e) {
    console.error("Error starting receiver:", e);
    // throw e;
    return false;
  }
});

/* ================= SETTINGS IPC ================= */

ipcMain.handle("settings:get", () => SETTINGS || {});
ipcMain.handle("settings:set", (_, s) => {
  SETTINGS = { ...(SETTINGS || {}), ...s };
  if (SETTINGS.storagePath) p2p.setStoragePath(SETTINGS.storagePath);
  saveSettings();
  return SETTINGS;
});

ipcMain.handle("dialog:select-folder", async () => {
  const res = await dialog.showOpenDialog({ properties: ["openDirectory"] });
  return res.canceled ? null : res.filePaths[0];
});

ipcMain.handle('receive:stop', () => {
  try {
    p2p.stopReceive();
    return true;
  } catch (e) {
    console.error('Error stopping receiver:', e);
    return false;
  }
});

ipcMain.handle('abort-send', () => {
  try {
    p2p.abortCurrentSend();
    return true;
  } catch (e) {
    console.error('Error aborting send:', e);
    return false;
  }
});

/* ================= LIFECYCLE ================= */

app.whenReady().then(() => {
  loadSettings();
  createWindow();
  startDiscoveryListener();
});

app.on("before-quit", () => {
  try { discoverySocket?.close(); } catch {}
  try { stopReceiverBroadcast(); } catch {}
  try { cleanupInterval && clearInterval(cleanupInterval); } catch {}
});
