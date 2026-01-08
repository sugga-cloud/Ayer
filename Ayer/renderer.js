document.addEventListener('DOMContentLoaded', () => {

  /* ================= ELEMENTS ================= */
  const splash = document.getElementById('splash');
  const app = document.getElementById('app');
  const backBtn = document.getElementById('backBtn');

  const sendBtn = document.getElementById('sendBtn');
  const recvBtn = document.getElementById('recvBtn');

  const devicesDiv = document.getElementById('devices');
  const status = document.getElementById('status');
  const fileInput = document.getElementById('file');
  const fileList = document.getElementById('fileList');

  const openSettings = document.getElementById('openSettings');
  const settingsModal = document.getElementById('settingsModal');
  const deviceName = document.getElementById('deviceName');
  const storagePath = document.getElementById('storagePath');
  const chooseFolder = document.getElementById('chooseFolder');
  const saveSettings = document.getElementById('saveSettings');
  const closeSettings = document.getElementById('closeSettings');

  /* ================= SAFETY CHECK ================= */
  if (!splash || !app) {
    console.error('Critical UI elements missing');
    return;
  }

  /* ================= FORCE VISIBILITY ================= */
  // 🔥 This prevents splash lock forever
  app.style.display = 'block';
  app.style.opacity = '0';

  /* ================= SPLASH ================= */
  gsap.to(splash, {
    opacity: 0,
    duration: 0.8,
    delay: 1.2,
    onComplete: () => {
      splash.style.display = 'none';
      gsap.to(app, {
        opacity: 1,
        y: 0,
        duration: 0.6,
        ease: 'power3.out'
      });
    }
  });

  /* ================= STATE ================= */
  let currentSection = 'mode';
  let selectedFiles = [];
  let seenDevices = new Set();
  let unsubscribeDiscovery = null;
  let unsubscribeTransferEvent = null;
  let unsubscribeTransferProgress = null;

  /* ================= HELPERS ================= */
  function setStatus(msg = '') {
    if (status) status.innerText = msg;
  }

  function showSection(id) {
    if (id === currentSection) return;

    const currentEl = document.getElementById(currentSection);
    const targetEl = document.getElementById(id);
    if (!currentEl || !targetEl) return;

    currentEl.style.display = 'none';
    targetEl.style.display = id === 'mode' ? 'block' : 'flex';
    currentSection = id;

    backBtn.style.pointerEvents = id === 'mode' ? 'none' : 'auto';
    backBtn.style.opacity = id === 'mode' ? '0' : '1';
  }

  /* ================= NAV ================= */
  sendBtn.onclick = async () => {
    showSection('send');
    devicesDiv.innerHTML = '';
    seenDevices.clear();
    setStatus('Scanning devices…');

    try {
      const cached = await window.api.getKnownDevices();
      cached.forEach(showDevice);

      unsubscribeDiscovery?.();
      unsubscribeDiscovery = window.api.onDeviceDiscovered(showDevice);
    } catch (e) {
      setStatus('Discovery unavailable');
    }
  };

recvBtn.onclick = async () => {
  showSection('receive');

  try {
    await window.api.discoveryStartReceiver();
    // start receiver without awaiting its completion so event listeners attach immediately
    window.api.receiveFile(); // start once (do not await)
    // prepare receiving UI
    if (receivingList) receivingList.innerHTML = '';
    if (receivingFrom) { receivingFrom.style.display = 'none'; receivingFrom.innerText = ''; }
    if (doneReceiveBtn) doneReceiveBtn.style.display = 'none';
  } catch (e) {
    setStatus('Already receiving');
  }
};


backBtn.onclick = async () => {

  // stop discovery broadcast
  await window.api.discoveryStopReceiver();

  // 🔥 stop TCP server
  await window.api.stopReceive();

  unsubscribeDiscovery?.();
  unsubscribeDiscovery = null;

  // unsubscribe transfer handlers
  try { unsubscribeTransferEvent?.(); } catch {}
  try { unsubscribeTransferProgress?.(); } catch {}
  unsubscribeTransferEvent = null;
  unsubscribeTransferProgress = null;

  showSection('mode');
  setStatus('');
};

  /* ================= FILE SELECT ================= */
  fileInput.onchange = () => {
    for (const f of fileInput.files) {
      if (!selectedFiles.some(x => x.name === f.name && x.size === f.size)) {
        selectedFiles.push(f);
      }
    }
    renderFileList();
    fileInput.value = '';
  };

  function renderFileList() {
    fileList.innerHTML = '';
    if (!selectedFiles.length) {
      fileList.innerHTML = '<p style="color:#64748b">No files selected</p>';
      return;
    }

    selectedFiles.forEach((f, i) => {
      const div = document.createElement('div');
      div.className = 'file-item';
      div.innerHTML = `<span>${f.name}</span><button>✕</button>`;
      div.querySelector('button').onclick = () => {
        selectedFiles.splice(i, 1);
        renderFileList();
      };
      fileList.appendChild(div);
    });
  }

  /* ================= DEVICE UI ================= */
  function showDevice(device) {
    if (currentSection !== 'send') return;
    const key = device.ip || device.id || device.name;
    console.log('renderer: discovered device ->', device);
    if (seenDevices.has(key)) return;
    seenDevices.add(key);

    const d = document.createElement('div');
    d.className = 'device';
    d.innerText = `${device.name} (${device.ip || 'unknown'})`;
    devicesDiv.appendChild(d);

    d.onclick = () => {
      if (!selectedFiles.length) return setStatus('Select files first');
      startSendingTo(device);
    };
  }

  /* ================= SENDING UI & LOGIC ================= */
  const sendingDeviceName = document.getElementById('sendingDeviceName');
  const sendingList = document.getElementById('sendingList');
  const cancelSendBtn = document.getElementById('cancelSend');
  const doneSendBtn = document.getElementById('doneSend');

  const receivingFrom = document.getElementById('receivingFrom');
  const receivingList = document.getElementById('receivingList');
  const doneReceiveBtn = document.getElementById('doneReceive');

  let cancelRequested = false;

  function makeProgressItem(file) {
    const row = document.createElement('div');
    row.style.display = 'flex';
    row.style.flexDirection = 'column';
    row.style.padding = '8px';
    row.style.borderRadius = '12px';
    row.style.background = '#fff';
    row.style.border = '1px solid #e2e8f0';

    const top = document.createElement('div');
    top.style.display = 'flex';
    top.style.justifyContent = 'space-between';
    top.style.alignItems = 'center';
    const nameEl = document.createElement('div');
    nameEl.style.fontWeight = '700';
    nameEl.style.overflow = 'hidden';
    nameEl.style.textOverflow = 'ellipsis';
    nameEl.style.whiteSpace = 'nowrap';
    nameEl.innerText = file.name;
    const percentEl = document.createElement('div');
    percentEl.style.fontSize = '0.85rem';
    percentEl.style.color = '#64748b';
    percentEl.innerText = '0%';
    top.appendChild(nameEl);
    top.appendChild(percentEl);

    const barWrap = document.createElement('div');
    barWrap.style.height = '8px';
    barWrap.style.background = '#f1f5f9';
    barWrap.style.borderRadius = '6px';
    barWrap.style.marginTop = '8px';
    const fill = document.createElement('div');
    fill.style.height = '100%';
    fill.style.width = '0%';
    fill.style.background = 'linear-gradient(90deg,#ff7e5f,#feb47b)';
    fill.style.borderRadius = '6px';
    barWrap.appendChild(fill);

    row.appendChild(top);
    row.appendChild(barWrap);

    return { row, percentEl, fill };
  }

  // Global transfer event listeners so UI updates even if Receive wasn't manually opened
  if (window.api && window.api.onTransferEvent) {
    // ensure list cleared
    if (receivingList) receivingList._items = [];
    unsubscribeTransferEvent = window.api.onTransferEvent(ev => {
      if (!ev) return;
      // ensure we are on receive screen
      if (currentSection !== 'receive') showSection('receive');
      // prepare UI containers
      if (receivingList) receivingList.innerHTML = '';
      if (receivingFrom) receivingFrom.style.display = 'none';
      if (doneReceiveBtn) doneReceiveBtn.style.display = 'none';

      // support both legacy meta and { type: 'start' }
      const filename = ev.filename || ev.fileName || ev.name;
      const total = Number(ev.filesize || ev.size || 0);
      if (!filename) return;
      const ui = makeProgressItem({ name: filename });
      ui.name = filename;
      ui.total = total;
      ui.remaining = total;
      receivingList.appendChild(ui.row);
      if (!receivingList._items) receivingList._items = [];
      receivingList._items.push(ui);
      if (receivingFrom) receivingFrom.innerText = 'From: ' + (ev.from || ev.ip || ev.hostname || 'Device');
    });
  }

  if (window.api && window.api.onTransferProgress) {
    unsubscribeTransferProgress = window.api.onTransferProgress(data => {
      const items = (receivingList && receivingList._items) || [];
      if (!items.length) return;
      if (typeof data === 'number') {
        // legacy: apply to first in-progress
        for (const it of items) {
          if (!it.total) continue;
          if (it.remaining > 0) {
            it.remaining = Math.max(0, it.remaining - data);
            const done = Math.round((1 - it.remaining / it.total) * 100);
            it.fill.style.width = `${done}%`;
            it.percentEl.innerText = `${done}%`;
            break;
          }
        }
      } else if (data && data.filename) {
        for (const it of items) {
          if (it.name === data.filename || it.name === data.fileName) {
            const total = data.total || it.total || 0;
            if (total > 0) {
              it.total = total;
              it.received = (it.received || 0) + (data.bytes || 0);
              it.remaining = Math.max(0, it.total - it.received);
              const done = Math.round((it.received / it.total) * 100);
              it.fill.style.width = `${done}%`;
              it.percentEl.innerText = `${done}%`;
            } else {
              it.received = (it.received || 0) + (data.bytes || 0);
              const pct = Math.min(99, Math.floor((it.received / ((it.total || it.received) || 1)) * 100));
              it.fill.style.width = `${pct}%`;
              it.percentEl.innerText = `${pct}%`;
            }
            break;
          }
        }
      }

      const allDone = items.length && items.every(i => i.total && i.remaining === 0);
      if (allDone && doneReceiveBtn) doneReceiveBtn.style.display = 'block';
    });
  }

  async function startSendingTo(device) {
    cancelRequested = false;
    showSection('sending');
    if (sendingDeviceName) sendingDeviceName.innerText = device.name || device.ip || 'Device';
    if (sendingList) sendingList.innerHTML = '';

    const items = selectedFiles.map(f => ({ file: f, ui: makeProgressItem(f) }));
    items.forEach(it => sendingList.appendChild(it.ui.row));

    if (cancelSendBtn) {
      cancelSendBtn.onclick = () => {
        cancelRequested = true;
        setStatus('Cancel requested');
        if (window.api && window.api.abortCurrentSend) window.api.abortCurrentSend();
      };
    }

    setStatus('Sending files...');

    for (let i = 0; i < items.length; i++) {
      const { file, ui } = items[i];
      if (cancelRequested) { ui.percentEl.innerText = 'Canceled'; break; }

      try {
        // listen for low-level transfer events to drive progress if available
        let unsubSendEvent = null;
        if (window.api && window.api.onTransferEvent) {
          unsubSendEvent = window.api.onTransferEvent(ev => {
            if (!ev || !ev.filename) return;
            if (ev.filename !== file.name) return;
            if (ev.type === 'progress' && ev.chunk) {
              // accumulate
              ui.sent = (ui.sent || 0) + ev.chunk;
              const pct = Math.round((ui.sent / (ui.total || file.size || 1)) * 100);
              ui.fill.style.width = `${pct}%`;
              ui.percentEl.innerText = `${pct}%`;
            }
            if (ev.type === 'end') {
              ui.fill.style.width = '100%'; ui.percentEl.innerText = '100%';
            }
          });
        }

        if (window.api && window.api.sendFileWithProgress) {
          await window.api.sendFileWithProgress(device.ip, file.path, progress => {
            ui.fill.style.width = `${Math.floor(progress * 100)}%`;
            ui.percentEl.innerText = `${Math.floor(progress * 100)}%`;
          });
          ui.fill.style.width = '100%'; ui.percentEl.innerText = '100%';
        } else if (window.api && window.api.sendFile) {
          const promise = window.api.sendFile(device.ip, file.path);
          let p = 0;
          const t = setInterval(() => {
            if (cancelRequested) { clearInterval(t); return; }
            p = Math.min(95, p + Math.random() * 15);
            ui.fill.style.width = `${Math.floor(p)}%`;
            ui.percentEl.innerText = `${Math.floor(p)}%`;
          }, 300);
          await promise;
          clearInterval(t);
          ui.fill.style.width = '100%'; ui.percentEl.innerText = '100%';
        } else {
          for (let p = 1; p <= 100; p += 10) {
            if (cancelRequested) break;
            ui.fill.style.width = `${p}%`;
            ui.percentEl.innerText = `${p}%`;
            await new Promise(r => setTimeout(r, 80));
          }
        }
        if (unsubSendEvent) try { unsubSendEvent(); } catch {}
      } catch (e) {
        ui.percentEl.innerText = 'Failed';
      }
    }

    setStatus('Sending complete');
    // toggle buttons: hide cancel, show done
    if (cancelSendBtn) cancelSendBtn.style.display = 'none';
    if (doneSendBtn) doneSendBtn.style.display = 'block';
  }

  // done send: return to mode and clean up
  if (doneSendBtn) {
    doneSendBtn.onclick = () => {
      // reset UI
      if (sendingList) sendingList.innerHTML = '';
      if (sendingDeviceName) sendingDeviceName.innerText = '';
      if (cancelSendBtn) cancelSendBtn.style.display = 'block';
      doneSendBtn.style.display = 'none';
      // clear selected files
      selectedFiles = [];
      renderFileList();
      // stop any active HTTP share
      if (activeShareToken && window.api && window.api.stopShare) {
        try { window.api.stopShare(activeShareToken); } catch (e) {}
        activeShareToken = null;
      }
      showSection('mode');
      setStatus('');
    };
  }

  // cancel send: stop and go back to send view
  if (cancelSendBtn) {
    cancelSendBtn.addEventListener('click', () => {
      cancelRequested = true;
      setStatus('Send canceled');
      // try to abort via API
      if (window.api && window.api.abortCurrentSend) window.api.abortCurrentSend();
      // go back to send section
      showSection('send');
    });
  }

  /* ================= SETTINGS ================= */
  openSettings.onclick = async () => {
    settingsModal.style.display = 'flex';
    const s = await window.api.getSettings();
    deviceName.value = s.deviceName || '';
    storagePath.value = s.storagePath || '';
  };

  closeSettings.onclick = () => {
    settingsModal.style.display = 'none';
  };

  // Show QR payload for manual scanning
  const showQrBtn = document.getElementById('showQrBtn');
  let qrModal = null;
  if (showQrBtn) {
    showQrBtn.onclick = async () => {
      try {
        const dataUrl = await window.api.getQrDataUrl();
        if (!dataUrl) throw new Error('No QR');
        qrModal = document.createElement('div');
        qrModal.style.position = 'fixed';
        qrModal.style.inset = '0';
        qrModal.style.display = 'flex';
        qrModal.style.alignItems = 'center';
        qrModal.style.justifyContent = 'center';
        qrModal.style.background = 'rgba(0,0,0,0.6)';
        qrModal.style.zIndex = 3000;
        qrModal.innerHTML = `<div style="background:#fff;padding:20px;border-radius:16px;text-align:center"><h4>Scan to Connect</h4><img src="${dataUrl}" alt="QR" style="width:300px;height:300px"/><div style="margin-top:12px"><button id=\"closeQr\" class=\"action-btn\">Close</button></div></div>`;
        document.body.appendChild(qrModal);
        document.getElementById('closeQr').onclick = () => { try { qrModal.remove(); } catch {} };
      } catch (e) {
        alert('Unable to generate QR');
      }
    };
  }

  // Desktop: allow uploading a QR image to scan (for connecting to mobile)
  const uploadQrBtn = document.getElementById('uploadQrBtn');
  const qrFileInput = document.getElementById('qrFileInput');
  if (uploadQrBtn && qrFileInput) {
    uploadQrBtn.onclick = () => qrFileInput.click();
    qrFileInput.onchange = async () => {
      const f = qrFileInput.files && qrFileInput.files[0];
      if (!f) return;
      const p = f.path || (f.getAsFile && f.getAsFile().path) || null;
      if (!p) { alert('File path unavailable'); return; }
      try {
        const payload = await window.api.decodeQrFromFile(p);
        if (!payload) { alert('No QR data found'); return; }
        const json = JSON.parse(payload);
        const device = {
          name: json.deviceName || json.hostname || json.ip,
          ip: json.ip,
          tcpPort: json.tcpPort || null
        };
        // start sending flow with selected files
        startSendingTo(device);
      } catch (e) { console.error(e); alert('Failed to decode QR'); }
    };
  }

  // Share selected files via HTTP + QR for mobile to scan
  const shareQrBtn = document.getElementById('shareQrBtn');
  let activeShareToken = null;
  if (shareQrBtn) {
    shareQrBtn.onclick = async () => {
      if (!selectedFiles.length) return setStatus('Add files to share');
      const paths = selectedFiles.map(f => f.path).filter(Boolean);
      if (!paths.length) return setStatus('No file paths available to share');
      setStatus('Starting share server...');
      const res = await window.api.startShare(paths);
      if (res && res.error) { setStatus('Share failed'); alert(res.error); return; }
      activeShareToken = res.token;
      // show QR modal
      const dataUrl = res.dataUrl;
      const qrModal = document.createElement('div');
      qrModal.style.position = 'fixed'; qrModal.style.inset = '0'; qrModal.style.display = 'flex'; qrModal.style.alignItems = 'center'; qrModal.style.justifyContent = 'center'; qrModal.style.background = 'rgba(0,0,0,0.6)'; qrModal.style.zIndex = 3000;
      qrModal.innerHTML = `<div style="background:#fff;padding:20px;border-radius:16px;text-align:center"><h4>Scan to Download</h4><img src="${dataUrl}" alt="QR" style="width:300px;height:300px"/><div style="margin-top:12px"><button id=\"closeShareQr\" class=\"action-btn\">Close</button><button id=\"stopShare\" class=\"action-btn\" style=\"margin-left:8px;background:#fff;color:#f00;\">Stop Share</button></div></div>`;
      document.body.appendChild(qrModal);
      document.getElementById('closeShareQr').onclick = () => { try { qrModal.remove(); } catch {} };
      document.getElementById('stopShare').onclick = async () => {
        try { await window.api.stopShare(activeShareToken); } catch(e){}
        try { qrModal.remove(); } catch(e){}
        activeShareToken = null;
      };
      setStatus('Share active: scan QR from mobile');
    };
  }

  // Manual IP add
  const manualIpInput = document.getElementById('manualIpInput');
  const addIpBtn = document.getElementById('addIpBtn');
  if (manualIpInput && addIpBtn) {
    addIpBtn.onclick = () => {
      const ip = manualIpInput.value && manualIpInput.value.trim();
      if (!ip) return setStatus('Enter a valid IP');
      const device = { name: ip, ip };
      showDevice(device);
      manualIpInput.value = '';
      setStatus('Added manual IP: ' + ip);
    };
  }

  chooseFolder.onclick = async () => {
    const p = await window.api.selectFolder();
    if (p) storagePath.value = p;
  };

  saveSettings.onclick = async () => {
    await window.api.setSettings({
      deviceName: deviceName.value,
      storagePath: storagePath.value
    });
    settingsModal.style.display = 'none';
  };

  // done receive handler: return to mode
  if (doneReceiveBtn) {
    doneReceiveBtn.onclick = () => {
      if (receivingList) receivingList.innerHTML = '';
      if (receivingFrom) { receivingFrom.innerText = ''; receivingFrom.style.display = 'none'; }
      doneReceiveBtn.style.display = 'none';
      showSection('mode');
    };
  }

});
