const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("api", {
  getLocalIP : () => ipcRenderer.invoke("get-local-ip"),

  /* ================= FILE TRANSFER ================= */
  sendFile: (ip, file) =>
    ipcRenderer.invoke("send-file", { ip, filePath: file }),

  receiveFile: () =>
    ipcRenderer.invoke("receive-file"),

  /* ================= DISCOVERY ================= */
  discoveryStartReceiver: () =>
    ipcRenderer.invoke("discovery:start-receiver"),
  stopReceive: () => ipcRenderer.invoke('receive:stop'),
  discoveryStopReceiver: () =>
    ipcRenderer.invoke("discovery:stop-receiver"),

  getKnownDevices: () =>
    ipcRenderer.invoke("discovery:get-devices"),

  onDeviceDiscovered: (cb) => {
    const handler = (_, device) => cb(device);
    ipcRenderer.on("discovery:device", handler);
    return () => ipcRenderer.removeListener("discovery:device", handler);
  },

  /* ================ TRANSFER EVENTS ================ */
  onTransferEvent: (cb) => {
    const handler = (_, ev) => cb(ev);
    ipcRenderer.on('transfer:event', handler);
    return () => ipcRenderer.removeListener('transfer:event', handler);
  },

  onTransferProgress: (cb) => {
    const handler = (_, data) => cb(data);
    ipcRenderer.on('transfer:progress', handler);
    return () => ipcRenderer.removeListener('transfer:progress', handler);
  },

  abortCurrentSend: () => ipcRenderer.invoke('abort-send'),

  /* ================= SETTINGS ================= */
  getSettings: () =>
    ipcRenderer.invoke("settings:get"),

  setSettings: (settings) =>
    ipcRenderer.invoke("settings:set", settings),

  selectFolder: () =>
    ipcRenderer.invoke("dialog:select-folder")
  ,
  getQrPayload: () => ipcRenderer.invoke('get-qr-payload')
  ,
  getQrDataUrl: () => ipcRenderer.invoke('get-qr-dataurl')
  ,
  decodeQrFromFile: (filePath) => ipcRenderer.invoke('decode-qr', filePath)
  ,
  startShare: (files) => ipcRenderer.invoke('start-share', files),
  stopShare: (token) => ipcRenderer.invoke('stop-share', token),
  payloadToQr: (payload) => ipcRenderer.invoke('payload-to-qr', payload)
});
