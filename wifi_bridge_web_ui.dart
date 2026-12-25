const String wifiBridgeWebUiHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Fyle — Wi-Fi PC Bridge</title>
<style>
  :root {
    --bg: #07070b;
    --surface: #121218;
    --elevated: #1b1b24;
    --border: rgba(255,255,255,0.09);
    --text: #f5f5f8;
    --muted: #9398ab;
    --accent: #7c5cff;
    --accent-2: #9b7bff;
    --danger: #ef4444;
    --success: #10b981;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    background: var(--bg);
    color: var(--text);
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Inter, sans-serif;
    min-height: 100vh;
    display: flex;
    flex-direction: column;
    -webkit-font-smoothing: antialiased;
  }
  header {
    position: sticky; top: 0; z-index: 20;
    background: rgba(12,12,18,0.84);
    backdrop-filter: blur(20px);
    border-bottom: 1px solid var(--border);
    padding: 14px 22px;
  }
  .top-row {
    max-width: 1120px; margin: 0 auto;
    display: flex; align-items: center; gap: 14px; flex-wrap: wrap;
  }
  .brand { display: flex; align-items: center; gap: 10px; font-weight: 800; font-size: 18px; letter-spacing: -0.4px; }
  .dot { width: 9px; height: 9px; border-radius: 50%; background: var(--success); box-shadow: 0 0 12px rgba(16,185,129,0.75); }
  .search-wrap { flex: 1; min-width: 180px; max-width: 360px; margin-left: auto; }
  input[type="search"], input[type="password"], input[type="text"] {
    width: 100%; background: var(--elevated); color: var(--text);
    border: 1px solid var(--border); border-radius: 12px;
    padding: 9px 13px; font-size: 14px; outline: none; transition: border-color 0.15s;
  }
  input:focus { border-color: var(--accent); }
  button, .btn {
    background: var(--elevated); color: var(--text); border: 1px solid var(--border);
    border-radius: 12px; padding: 9px 14px; font-size: 13.5px; font-weight: 600;
    cursor: pointer; transition: transform 0.1s, background 0.15s, border-color 0.15s;
    display: inline-flex; align-items: center; gap: 6px; text-decoration: none;
  }
  button:hover, .btn:hover { background: #262634; }
  button:active, .btn:active { transform: scale(0.97); }
  .btn-primary {
    background: linear-gradient(135deg, var(--accent-2), var(--accent));
    border-color: transparent; color: #fff;
    box-shadow: 0 6px 18px rgba(124,92,255,0.28);
  }
  .btn-primary:hover { filter: brightness(1.06); }
  .btn-danger { color: var(--danger); border-color: rgba(239,68,68,0.28); }
  main {
    flex: 1; width: 100%; max-width: 1120px; margin: 0 auto;
    padding: 18px 22px 64px;
  }

  /* Quick Share (From Phone) Banner */
  .quick-share {
    background: linear-gradient(135deg, rgba(142,107,255,0.16), rgba(104,66,255,0.08));
    border: 1px solid rgba(155,123,255,0.34);
    border-radius: 22px;
    padding: 16px 18px;
    margin-bottom: 18px;
  }
  .qs-head {
    display: flex; align-items: center; justify-content: space-between;
    gap: 12px; flex-wrap: wrap; margin-bottom: 12px;
  }
  .qs-title { display: flex; align-items: center; gap: 9px; font-size: 15px; font-weight: 800; }
  .qs-badge {
    background: var(--accent); color: #fff; font-size: 11px; font-weight: 800;
    padding: 2px 8px; border-radius: 99px;
  }
  .qs-grid {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
    gap: 10px;
  }
  .qs-card {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 16px; padding: 10px;
    display: flex; align-items: center; gap: 11px;
  }
  .qs-thumb {
    width: 48px; height: 48px; border-radius: 12px;
    object-fit: cover; background: var(--elevated);
    display: flex; align-items: center; justify-content: center;
    font-size: 20px; flex-shrink: 0; overflow: hidden;
  }
  .qs-thumb img { width: 100%; height: 100%; object-fit: cover; display: block; }
  .qs-info { flex: 1; min-width: 0; }
  .qs-name { font-size: 13px; font-weight: 700; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .qs-size { font-size: 11.5px; color: var(--muted); margin-top: 2px; }
  .qs-dl { padding: 6px 10px; font-size: 12px; border-radius: 10px; flex-shrink: 0; }

  /* Live Transfers Panel */
  .transfers-panel {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 20px; padding: 14px 16px; margin-bottom: 18px;
  }
  .tp-head {
    display: flex; align-items: center; justify-content: space-between;
    margin-bottom: 10px; font-size: 13.5px; font-weight: 800; color: var(--text);
  }
  .tp-list { display: flex; flex-direction: column; gap: 10px; }
  .tx-item {
    display: flex; align-items: center; gap: 12px;
    background: var(--elevated); border: 1px solid var(--border);
    border-radius: 14px; padding: 10px 12px;
  }
  .tx-thumb {
    width: 44px; height: 44px; border-radius: 11px;
    background: #232330; flex-shrink: 0; overflow: hidden;
    display: flex; align-items: center; justify-content: center; font-size: 18px;
  }
  .tx-thumb img, .tx-thumb video { width: 100%; height: 100%; object-fit: cover; display: block; }
  .tx-body { flex: 1; min-width: 0; }
  .tx-top { display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 5px; }
  .tx-name { font-size: 13px; font-weight: 700; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .tx-stat { font-size: 12px; font-weight: 700; color: var(--accent-2); white-space: nowrap; font-variant-numeric: tabular-nums; }
  .tx-stat.up { color: var(--success); }
  .tx-stat.err { color: var(--danger); }
  .progress-track { height: 6px; background: rgba(255,255,255,0.08); border-radius: 99px; overflow: hidden; }
  .progress-fill { height: 100%; background: linear-gradient(90deg, var(--accent-2), var(--accent)); width: 0%; transition: width 0.12s linear; }
  .progress-fill.up { background: linear-gradient(90deg, #34d399, #10b981); }
  .progress-fill.err { background: var(--danger); }
  .tx-sub { font-size: 11px; color: var(--muted); margin-top: 4px; font-variant-numeric: tabular-nums; }

  .toolbar {
    display: flex; align-items: center; justify-content: space-between;
    gap: 12px; flex-wrap: wrap; margin-bottom: 14px;
  }
  .breadcrumbs { display: flex; align-items: center; gap: 6px; overflow-x: auto; padding-bottom: 2px; }
  .crumb {
    padding: 5px 10px; border-radius: 9px; font-size: 13px; color: var(--muted);
    cursor: pointer; white-space: nowrap; border: 1px solid transparent;
  }
  .crumb:hover { color: var(--text); background: var(--elevated); }
  .crumb.active { color: var(--text); background: var(--elevated); border-color: var(--border); font-weight: 600; }
  .dropzone {
    border: 1.5px dashed rgba(155,123,255,0.38); border-radius: 18px;
    background: var(--surface); padding: 20px; text-align: center;
    margin-bottom: 16px; transition: border-color 0.15s, background 0.15s;
    cursor: pointer;
  }
  .dropzone.drag { border-color: var(--accent-2); background: rgba(124,92,255,0.12); }
  .dropzone p { color: var(--muted); font-size: 13.5px; }
  .dropzone strong { color: var(--text); }
  .list {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 20px; overflow: hidden;
  }
  .row {
    display: grid; grid-template-columns: 48px 1fr 100px 140px auto;
    align-items: center; gap: 12px; padding: 11px 16px;
    border-bottom: 1px solid var(--border); transition: background 0.12s;
  }
  .row:last-child { border-bottom: none; }
  .row:hover { background: rgba(255,255,255,0.03); }
  .icon-box {
    width: 44px; height: 44px; border-radius: 12px;
    display: flex; align-items: center; justify-content: center;
    background: var(--elevated); font-size: 19px; overflow: hidden; flex-shrink: 0;
  }
  .icon-box img { width: 100%; height: 100%; object-fit: cover; display: block; }
  .icon-box.folder { background: rgba(124,92,255,0.20); color: var(--accent-2); }
  .name { font-size: 14.5px; font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; cursor: pointer; }
  .meta { font-size: 12.5px; color: var(--muted); font-variant-numeric: tabular-nums; white-space: nowrap; }
  .actions { display: flex; gap: 6px; justify-content: flex-end; }
  .actions button, .actions a { padding: 6px 11px; font-size: 12.5px; border-radius: 9px; }
  .empty { padding: 48px 20px; text-align: center; color: var(--muted); font-size: 14px; }
  .auth-overlay {
    position: fixed; inset: 0; background: rgba(0,0,0,0.92); backdrop-filter: blur(20px);
    display: flex; align-items: center; justify-content: center; z-index: 100; padding: 20px;
  }
  .auth-card {
    width: 100%; max-width: 340px; background: var(--surface);
    border: 1px solid var(--border); border-radius: 24px; padding: 28px; text-align: center;
  }
  .auth-card h2 { font-size: 20px; margin-bottom: 8px; }
  .auth-card p { font-size: 13.5px; color: var(--muted); margin-bottom: 18px; }
  .pin-input { text-align: center; letter-spacing: 10px; font-size: 22px; font-weight: 700; margin-bottom: 14px; }
  .error { color: var(--danger); font-size: 12.5px; margin-top: 8px; min-height: 18px; }
  .hidden { display: none !important; }
  .toast {
    position: fixed; bottom: 24px; left: 50%; transform: translateX(-50%);
    background: #22222e; color: var(--text); border: 1px solid var(--border);
    padding: 10px 18px; border-radius: 14px; font-size: 13.5px; z-index: 90;
    box-shadow: 0 10px 30px rgba(0,0,0,0.5);
  }
  @media (max-width: 680px) {
    .row { grid-template-columns: 44px 1fr auto; }
    .meta.date, .meta.size { display: none; }
  }
</style>
</head>
<body>
<header>
  <div class="top-row">
    <div class="brand"><span class="dot"></span>Fyle Bridge</div>
    <div class="search-wrap">
      <input type="search" id="searchInput" placeholder="Search current folder…" />
    </div>
    <button id="newFolderBtn">+ Folder</button>
    <button id="uploadBtn" class="btn-primary">Upload</button>
    <input type="file" id="filePicker" multiple class="hidden" />
  </div>
</header>

<main>
  <!-- From Phone (Quick Share) Banner -->
  <section class="quick-share hidden" id="quickShareSection">
    <div class="qs-head">
      <div class="qs-title">
        <span>From Phone</span>
        <span class="qs-badge" id="qsCount">0</span>
      </div>
      <button class="btn-primary" id="downloadAllBtn">Download All</button>
    </div>
    <div class="qs-grid" id="qsGrid"></div>
  </section>

  <!-- Live Transfers Panel (Uploads & Downloads with thumbnails + speed) -->
  <section class="transfers-panel hidden" id="transfersPanel">
    <div class="tp-head">
      <span>Live Transfers</span>
      <button id="clearTxBtn" style="padding:4px 10px;font-size:11.5px;border-radius:8px;">Clear done</button>
    </div>
    <div class="tp-list" id="transfersList"></div>
  </section>

  <div class="toolbar">
    <div class="breadcrumbs" id="breadcrumbs"></div>
    <span class="meta" id="itemCount"></span>
  </div>

  <div class="dropzone" id="dropzone">
    <p><strong>Drop files here</strong> to upload directly into this folder — or click to browse</p>
  </div>

  <div class="list" id="fileList"></div>
</main>

<div class="auth-overlay hidden" id="authOverlay">
  <div class="auth-card">
    <h2>PIN Required</h2>
    <p>Enter the 4-digit PIN displayed in Fyle on your phone.</p>
    <input class="pin-input" id="pinInput" type="password" inputmode="numeric" maxlength="4" placeholder="••••" />
    <button class="btn-primary" style="width:100%;justify-content:center;" id="pinSubmit">Unlock</button>
    <div class="error" id="pinError"></div>
  </div>
</div>

<div class="toast hidden" id="toast"></div>

<script>
(() => {
  const MAX_STREAM_DOWNLOAD_BYTES = 500 * 1024 * 1024; // ~500 MB
  let currentPath = '';
  let entries = [];
  let sharedItems = [];
  let lastSharedSig = '';
  let isAuthed = true;

  const breadcrumbsEl = document.getElementById('breadcrumbs');
  const fileListEl = document.getElementById('fileList');
  const itemCountEl = document.getElementById('itemCount');
  const searchInput = document.getElementById('searchInput');
  const dropzone = document.getElementById('dropzone');
  const filePicker = document.getElementById('filePicker');
  const transfersPanel = document.getElementById('transfersPanel');
  const transfersList = document.getElementById('transfersList');
  const clearTxBtn = document.getElementById('clearTxBtn');
  const qsSection = document.getElementById('quickShareSection');
  const qsGrid = document.getElementById('qsGrid');
  const qsCount = document.getElementById('qsCount');
  const downloadAllBtn = document.getElementById('downloadAllBtn');
  const authOverlay = document.getElementById('authOverlay');
  const pinInput = document.getElementById('pinInput');
  const pinError = document.getElementById('pinError');
  const toastEl = document.getElementById('toast');

  function toast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.remove('hidden');
    clearTimeout(window.__t);
    window.__t = setTimeout(() => toastEl.classList.add('hidden'), 2400);
  }

  function fmtBytes(b) {
    if (!b || b <= 0) return '0 B';
    const u = ['B','KB','MB','GB','TB'];
    let i = 0; let v = b;
    while (v >= 1000 && i < u.length - 1) { v /= 1000; i++; }
    return (i === 0 ? v : v.toFixed(v >= 100 ? 0 : 1)) + ' ' + u[i];
  }

  function fmtSpeed(bps) {
    if (!bps || bps <= 0) return '';
    return fmtBytes(bps) + '/s';
  }

  function fmtDate(ms) {
    if (!ms) return '';
    return new Date(ms).toLocaleDateString(undefined, { month: 'short', day: 'numeric', year: 'numeric' });
  }

  function iconFor(name) {
    const ext = (name || '').split('.').pop().toLowerCase();
    if (['jpg','jpeg','png','gif','webp','heic','bmp'].includes(ext)) return '🖼️';
    if (['mp4','mkv','mov','avi','webm','m4v'].includes(ext)) return '🎬';
    if (['mp3','wav','flac','m4a','aac','ogg'].includes(ext)) return '🎵';
    if (['zip','rar','7z','tar','gz'].includes(ext)) return '🗜️';
    if (['apk'].includes(ext)) return '📦';
    if (['pdf','doc','docx','txt','md','xls','xlsx','ppt','pptx'].includes(ext)) return '📄';
    return '📃';
  }

  function syncTransfersVisibility() {
    if (transfersList.children.length === 0) {
      transfersPanel.classList.add('hidden');
    } else {
      transfersPanel.classList.remove('hidden');
    }
  }

  function createTransferCard({ name, direction, thumbUrl, fileObject, totalBytes }) {
    const card = document.createElement('div');
    card.className = 'tx-item';
    card.dataset.done = '0';

    const thumb = document.createElement('div');
    thumb.className = 'tx-thumb';
    let objectUrl = null;
    if (fileObject && fileObject.type) {
      if (fileObject.type.startsWith('image/')) {
        objectUrl = URL.createObjectURL(fileObject);
        const img = document.createElement('img');
        img.src = objectUrl;
        thumb.appendChild(img);
      } else if (fileObject.type.startsWith('video/')) {
        objectUrl = URL.createObjectURL(fileObject);
        const vid = document.createElement('video');
        vid.src = objectUrl;
        vid.muted = true;
        vid.playsInline = true;
        thumb.appendChild(vid);
      } else {
        thumb.textContent = iconFor(name);
      }
    } else if (thumbUrl) {
      const img = document.createElement('img');
      img.src = thumbUrl;
      img.onerror = () => { thumb.textContent = iconFor(name); };
      thumb.appendChild(img);
    } else {
      thumb.textContent = iconFor(name);
    }

    const body = document.createElement('div');
    body.className = 'tx-body';

    const top = document.createElement('div');
    top.className = 'tx-top';
    const nameEl = document.createElement('div');
    nameEl.className = 'tx-name';
    nameEl.textContent = name;
    const statEl = document.createElement('div');
    statEl.className = 'tx-stat ' + (direction === 'up' ? 'up' : '');
    statEl.textContent = (direction === 'up' ? '↑ 0%' : '↓ 0%');
    top.append(nameEl, statEl);

    const track = document.createElement('div');
    track.className = 'progress-track';
    const fill = document.createElement('div');
    fill.className = 'progress-fill ' + (direction === 'up' ? 'up' : '');
    track.appendChild(fill);

    const sub = document.createElement('div');
    sub.className = 'tx-sub';
    sub.textContent = '0 B' + (totalBytes > 0 ? ' / ' + fmtBytes(totalBytes) : '');

    body.append(top, track, sub);
    card.append(thumb, body);
    transfersList.prepend(card);
    syncTransfersVisibility();

    return {
      card,
      update(loaded, total, speedBps) {
        const denom = total > 0 ? total : totalBytes;
        const pct = denom > 0 ? Math.min(100, Math.round((loaded / denom) * 100)) : 0;
        const spd = fmtSpeed(speedBps);
        fill.style.width = pct + '%';
        statEl.textContent = (direction === 'up' ? '↑ ' : '↓ ') + pct + '%' + (spd ? ' • ' + spd : '');
        sub.textContent = fmtBytes(loaded) + (denom > 0 ? ' / ' + fmtBytes(denom) : '');
      },
      done(finalBytes) {
        card.dataset.done = '1';
        fill.style.width = '100%';
        statEl.textContent = (direction === 'up' ? 'Uploaded ✓' : 'Saved ✓');
        sub.textContent = fmtBytes(finalBytes || totalBytes);
        if (objectUrl) {
          setTimeout(() => { try { URL.revokeObjectURL(objectUrl); } catch (_) {} }, 5000);
        }
      },
      fail(label) {
        card.dataset.done = '1';
        fill.style.width = '100%';
        fill.classList.add('err');
        statEl.className = 'tx-stat err';
        statEl.textContent = label || 'Failed';
        if (objectUrl) {
          try { URL.revokeObjectURL(objectUrl); } catch (_) {}
        }
      }
    };
  }

  async function api(url, opts = {}) {
    const res = await fetch(url, opts);
    if (res.status === 401) {
      isAuthed = false;
      authOverlay.classList.remove('hidden');
      pinInput.focus();
      throw new Error('AUTH_REQUIRED');
    }
    return res;
  }

  async function loadDir(path = '') {
    try {
      const res = await api('/api/list?path=' + encodeURIComponent(path));
      if (!res.ok) throw new Error('Failed to load directory');
      const data = await res.json();
      isAuthed = true;
      currentPath = data.path;
      entries = data.entries || [];
      renderBreadcrumbs(data.relativePath || '');
      renderList();
    } catch (e) {
      if (e.message !== 'AUTH_REQUIRED') toast('Could not load folder');
    }
  }

  async function pollShared() {
    if (!isAuthed) return;
    try {
      const res = await fetch('/api/shared');
      if (res.status === 401) return;
      if (!res.ok) return;
      const data = await res.json();
      const next = data.items || [];
      const sig = JSON.stringify(next.map(i => [i.id, i.status, i.sizeBytes]));
      if (sig !== lastSharedSig) {
        lastSharedSig = sig;
        sharedItems = next;
        renderQuickShare();
      }
    } catch (_) {}
  }

  function renderQuickShare() {
    if (!sharedItems.length) {
      qsSection.classList.add('hidden');
      qsGrid.innerHTML = '';
      return;
    }
    qsSection.classList.remove('hidden');
    qsCount.textContent = String(sharedItems.length);
    qsGrid.innerHTML = '';

    sharedItems.forEach(item => {
      const card = document.createElement('div');
      card.className = 'qs-card';

      const thumb = document.createElement('div');
      thumb.className = 'qs-thumb';
      const thumbUrl = item.hasThumbnail ? ('/api/thumb?sharedId=' + encodeURIComponent(item.id)) : null;
      if (thumbUrl) {
        const img = document.createElement('img');
        img.src = thumbUrl;
        img.loading = 'lazy';
        img.onerror = () => { thumb.textContent = iconFor(item.name); };
        thumb.appendChild(img);
      } else {
        thumb.textContent = iconFor(item.name);
      }

      const info = document.createElement('div');
      info.className = 'qs-info';
      const nm = document.createElement('div');
      nm.className = 'qs-name';
      nm.textContent = item.name;
      const sz = document.createElement('div');
      sz.className = 'qs-size';
      sz.textContent = fmtBytes(item.sizeBytes) + (item.status === 'sent' ? ' • Sent ✓' : '');
      info.append(nm, sz);

      const dl = document.createElement('button');
      dl.className = 'qs-dl btn-primary';
      dl.textContent = 'Download';
      dl.onclick = () => downloadWithProgress({
        url: '/api/download?sharedId=' + encodeURIComponent(item.id),
        name: item.name,
        sizeBytes: item.sizeBytes || 0,
        thumbUrl
      });

      card.append(thumb, info, dl);
      qsGrid.appendChild(card);
    });
  }

  async function downloadWithProgress({ url, name, sizeBytes, thumbUrl }) {
    // Smooth native browser download fallback for massive files (> ~500 MB)
    if (sizeBytes && sizeBytes > MAX_STREAM_DOWNLOAD_BYTES) {
      window.location.href = url;
      toast('Downloading ' + name + '…');
      return;
    }

    const tx = createTransferCard({
      name,
      direction: 'down',
      thumbUrl,
      totalBytes: sizeBytes || 0
    });

    try {
      const res = await fetch(url);
      if (res.status === 401) {
        authOverlay.classList.remove('hidden');
        tx.card.remove();
        syncTransfersVisibility();
        return;
      }
      if (!res.ok || !res.body) {
        throw new Error('HTTP ' + res.status);
      }

      const headerLen = parseInt(res.headers.get('Content-Length') || '0', 10);
      const total = headerLen > 0 ? headerLen : (sizeBytes || 0);
      if (total > MAX_STREAM_DOWNLOAD_BYTES) {
        tx.card.remove();
        syncTransfersVisibility();
        window.location.href = url;
        return;
      }

      const reader = res.body.getReader();
      const chunks = [];
      let loaded = 0;
      const startTime = performance.now();
      let lastEmit = 0;

      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        chunks.push(value);
        loaded += value.byteLength;
        const now = performance.now();
        if (now - lastEmit >= 100) {
          lastEmit = now;
          const elapsed = Math.max(0.05, (now - startTime) / 1000);
          tx.update(loaded, total, loaded / elapsed);
        }
      }

      const blob = new Blob(chunks);
      const blobUrl = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = blobUrl;
      a.download = name;
      document.body.appendChild(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(blobUrl), 3000);

      tx.done(loaded);
      pollShared();
    } catch (_) {
      tx.fail('Download failed');
    }
  }

  function renderBreadcrumbs(rel) {
    breadcrumbsEl.innerHTML = '';
    const parts = rel.split('/').filter(Boolean);
    const rootBtn = document.createElement('span');
    rootBtn.className = 'crumb' + (parts.length === 0 ? ' active' : '');
    rootBtn.textContent = 'Internal';
    rootBtn.onclick = () => loadDir('');
    breadcrumbsEl.appendChild(rootBtn);

    let acc = '';
    parts.forEach((p, idx) => {
      const sep = document.createElement('span');
      sep.style.color = '#5a5a68';
      sep.textContent = '›';
      breadcrumbsEl.appendChild(sep);

      acc += (acc ? '/' : '') + p;
      const target = acc;
      const btn = document.createElement('span');
      btn.className = 'crumb' + (idx === parts.length - 1 ? ' active' : '');
      btn.textContent = p;
      btn.onclick = () => loadDir(target);
      breadcrumbsEl.appendChild(btn);
    });
  }

  function renderList() {
    const q = searchInput.value.trim().toLowerCase();
    const filtered = q ? entries.filter(e => e.name.toLowerCase().includes(q)) : entries;
    itemCountEl.textContent = filtered.length + (filtered.length === 1 ? ' item' : ' items');

    if (filtered.length === 0) {
      fileListEl.innerHTML = '<div class="empty">No files here</div>';
      return;
    }

    fileListEl.innerHTML = '';
    filtered.forEach(item => {
      const row = document.createElement('div');
      row.className = 'row';

      const icon = document.createElement('div');
      icon.className = 'icon-box' + (item.isDirectory ? ' folder' : '');
      const thumbUrl = (!item.isDirectory && item.hasThumbnail)
        ? ('/api/thumb?path=' + encodeURIComponent(item.relativePath))
        : null;
      if (thumbUrl) {
        const img = document.createElement('img');
        img.src = thumbUrl;
        img.loading = 'lazy';
        img.onerror = () => { icon.textContent = iconFor(item.name); };
        icon.appendChild(img);
      } else {
        icon.textContent = item.isDirectory ? '📁' : iconFor(item.name);
      }

      const name = document.createElement('div');
      name.className = 'name';
      name.textContent = item.name;
      name.onclick = () => {
        if (item.isDirectory) loadDir(item.relativePath);
        else downloadWithProgress({
          url: '/api/download?path=' + encodeURIComponent(item.relativePath),
          name: item.name,
          sizeBytes: item.sizeBytes || 0,
          thumbUrl
        });
      };

      const size = document.createElement('div');
      size.className = 'meta size';
      size.textContent = item.isDirectory ? 'Folder' : fmtBytes(item.sizeBytes);

      const date = document.createElement('div');
      date.className = 'meta date';
      date.textContent = fmtDate(item.modifiedMs);

      const actions = document.createElement('div');
      actions.className = 'actions';
      if (!item.isDirectory) {
        const dl = document.createElement('button');
        dl.textContent = 'Download';
        dl.onclick = () => downloadWithProgress({
          url: '/api/download?path=' + encodeURIComponent(item.relativePath),
          name: item.name,
          sizeBytes: item.sizeBytes || 0,
          thumbUrl
        });
        actions.appendChild(dl);
      }
      const del = document.createElement('button');
      del.className = 'btn-danger';
      del.textContent = 'Delete';
      del.onclick = () => deleteItem(item);
      actions.appendChild(del);

      row.append(icon, name, size, date, actions);
      fileListEl.appendChild(row);
    });
  }

  async function deleteItem(item) {
    if (!confirm('Delete "' + item.name + '" permanently?')) return;
    try {
      const res = await api('/api/delete', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ path: item.relativePath })
      });
      if (!res.ok) throw new Error();
      toast('Deleted ' + item.name);
      loadDir(currentPath);
    } catch (e) {
      if (e.message !== 'AUTH_REQUIRED') toast('Delete failed');
    }
  }

  async function createFolder() {
    const name = prompt('New folder name:');
    if (!name || !name.trim()) return;
    try {
      const res = await api('/api/mkdir', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ parent: currentPath, name: name.trim() })
      });
      if (!res.ok) throw new Error();
      toast('Created "' + name.trim() + '"');
      loadDir(currentPath);
    } catch (e) {
      if (e.message !== 'AUTH_REQUIRED') toast('Could not create folder');
    }
  }

  function uploadFiles(fileList) {
    const files = Array.from(fileList || []);
    if (!files.length) return;
    files.forEach(file => uploadSingle(file));
  }

  function uploadSingle(file) {
    const tx = createTransferCard({
      name: file.name,
      direction: 'up',
      fileObject: file,
      totalBytes: file.size || 0
    });

    const xhr = new XMLHttpRequest();
    const startTime = performance.now();
    xhr.open('POST', '/api/upload?dir=' + encodeURIComponent(currentPath) + '&name=' + encodeURIComponent(file.name));
    xhr.upload.onprogress = (e) => {
      if (e.lengthComputable) {
        const elapsed = Math.max(0.05, (performance.now() - startTime) / 1000);
        tx.update(e.loaded, e.total, e.loaded / elapsed);
      }
    };
    xhr.onload = () => {
      if (xhr.status === 401) {
        authOverlay.classList.remove('hidden');
        tx.card.remove();
        syncTransfersVisibility();
        return;
      }
      if (xhr.status >= 200 && xhr.status < 300) {
        tx.done(file.size);
        loadDir(currentPath);
      } else {
        tx.fail('Upload failed');
      }
    };
    xhr.onerror = () => tx.fail('Network error');
    xhr.send(file);
  }

  async function unlockPin() {
    pinError.textContent = '';
    const res = await fetch('/api/auth', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ pin: pinInput.value.trim() })
    });
    if (res.ok) {
      isAuthed = true;
      authOverlay.classList.add('hidden');
      pinInput.value = '';
      loadDir(currentPath);
      pollShared();
    } else {
      pinError.textContent = 'Incorrect PIN';
    }
  }

  searchInput.addEventListener('input', renderList);
  document.getElementById('newFolderBtn').onclick = createFolder;
  document.getElementById('uploadBtn').onclick = () => filePicker.click();
  dropzone.onclick = () => filePicker.click();
  filePicker.onchange = (e) => { uploadFiles(e.target.files); filePicker.value = ''; };
  document.getElementById('pinSubmit').onclick = unlockPin;
  pinInput.onkeydown = (e) => { if (e.key === 'Enter') unlockPin(); };
  clearTxBtn.onclick = () => {
    Array.from(transfersList.children).forEach(el => {
      if (el.dataset.done === '1') el.remove();
    });
    syncTransfersVisibility();
  };
  downloadAllBtn.onclick = () => {
    sharedItems.forEach((item, idx) => {
      setTimeout(() => {
        downloadWithProgress({
          url: '/api/download?sharedId=' + encodeURIComponent(item.id),
          name: item.name,
          sizeBytes: item.sizeBytes || 0,
          thumbUrl: item.hasThumbnail ? ('/api/thumb?sharedId=' + encodeURIComponent(item.id)) : null
        });
      }, idx * 250);
    });
  };

  ['dragenter','dragover'].forEach(evt => {
    dropzone.addEventListener(evt, (e) => { e.preventDefault(); dropzone.classList.add('drag'); });
  });
  ['dragleave','drop'].forEach(evt => {
    dropzone.addEventListener(evt, (e) => { e.preventDefault(); dropzone.classList.remove('drag'); });
  });
  dropzone.addEventListener('drop', (e) => uploadFiles(e.dataTransfer.files));

  loadDir('');
  pollShared();
  setInterval(pollShared, 1500);
})();
</script>
</body>
</html>
''';
