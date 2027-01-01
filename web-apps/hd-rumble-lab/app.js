import { HAPTIC_PRESETS } from './presets.js';
import {
  compileEnvelopeToPwm,
  fireGamepadDualRumble,
  playDualSenseSynth,
  playTriggerTickAudio,
  sampleEnvelope,
} from './haptics-engine.js';
import { buildHapticPresetsModuleLuau, buildSingleCueLuau } from './luau-export.js';

const hasVibrateApi = typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function';
const isMobileUa = /Android|iPhone|iPad|Mobile/i.test(navigator.userAgent || '');

const state = {
  role: isMobileUa ? 'phone' : 'pc',
  deviceLabel: /SM-G975/i.test(navigator.userAgent || '')
    ? 'Samsung S10+'
    : isMobileUa
      ? 'Android Phone'
      : 'PC Studio',
  armed: false,
  selectedCue: HAPTIC_PRESETS[0],
  activeGroup: 'All',
  searchQuery: '',
  scale: 1.0,
  gapOffset: 0,
  minPulseMs: 16,
  pwmFrameMs: 24,
  syncEnabled: true,
  loopEnabled: false,
  audioEnabled: true,
  ws: null,
  wsConnected: false,
  reconnectTimer: null,
  pingTimer: null,
  loopTimer: null,
  latencyMs: null,
  peers: [],
  logs: [],
  playheadRaf: null,
  playheadStart: 0,
  playheadDuration: 0,
  holdActive: false,
  holdTension: 0,
  holdTimer: null,
};

const el = {
  rolePcBtn: document.getElementById('rolePcBtn'),
  rolePhoneBtn: document.getElementById('rolePhoneBtn'),
  offlineBanner: document.getElementById('offlineBanner'),
  offlineMessage: document.getElementById('offlineMessage'),
  btnReconnect: document.getElementById('btnReconnect'),
  kpiDeviceCard: document.getElementById('kpiDeviceCard'),
  kpiLinkValue: document.getElementById('kpiLinkValue'),
  kpiLinkSub: document.getElementById('kpiLinkSub'),
  kpiLatencyValue: document.getElementById('kpiLatencyValue'),
  kpiLatencySub: document.getElementById('kpiLatencySub'),
  kpiDurationValue: document.getElementById('kpiDurationValue'),
  kpiBurstValue: document.getElementById('kpiBurstValue'),
  kpiVibrateSub: document.getElementById('kpiVibrateSub'),
  scopeCueName: document.getElementById('scopeCueName'),
  scopeCueNotes: document.getElementById('scopeCueNotes'),
  scopeCueGroup: document.getElementById('scopeCueGroup'),
  scopePatternReadout: document.getElementById('scopePatternReadout'),
  scopeCanvas: document.getElementById('scopeCanvas'),
  btnFirePrimary: document.getElementById('btnFirePrimary'),
  firePrimaryLabel: document.getElementById('firePrimaryLabel'),
  btnStopMotor: document.getElementById('btnStopMotor'),
  btnRawDiag: document.getElementById('btnRawDiag'),
  btnArmPhone: document.getElementById('btnArmPhone'),
  armPhoneLabel: document.getElementById('armPhoneLabel'),
  diagStrip: document.getElementById('diagStrip'),
  cueCountLabel: document.getElementById('cueCountLabel'),
  cueSearch: document.getElementById('cueSearch'),
  cueTableWrap: document.getElementById('cueTableWrap'),
  cueTableBody: document.getElementById('cueTableBody'),
  cueEmptyState: document.getElementById('cueEmptyState'),
  btnResetFilters: document.getElementById('btnResetFilters'),
  scaleRange: document.getElementById('scaleRange'),
  scaleReadout: document.getElementById('scaleReadout'),
  gapRange: document.getElementById('gapRange'),
  gapReadout: document.getElementById('gapReadout'),
  minPulseRange: document.getElementById('minPulseRange'),
  minPulseReadout: document.getElementById('minPulseReadout'),
  pwmFrameRange: document.getElementById('pwmFrameRange'),
  pwmFrameReadout: document.getElementById('pwmFrameReadout'),
  btnAdaptiveHold: document.getElementById('btnAdaptiveHold'),
  triggerTensionText: document.getElementById('triggerTensionText'),
  triggerTensionBar: document.getElementById('triggerTensionBar'),
  swSync: document.getElementById('swSync'),
  swLoop: document.getElementById('swLoop'),
  swAudio: document.getElementById('swAudio'),
  customForm: document.getElementById('customForm'),
  customPatternInput: document.getElementById('customPatternInput'),
  customPatternError: document.getElementById('customPatternError'),
  connectPanel: document.getElementById('connectPanel'),
  serverPortTag: document.getElementById('serverPortTag'),
  infoSkeleton: document.getElementById('infoSkeleton'),
  infoContent: document.getElementById('infoContent'),
  adbCmdText: document.getElementById('adbCmdText'),
  btnCopyAdb: document.getElementById('btnCopyAdb'),
  lanUrlList: document.getElementById('lanUrlList'),
  peerList: document.getElementById('peerList'),
  triggerLogList: document.getElementById('triggerLogList'),
  btnClearLog: document.getElementById('btnClearLog'),
  luauCodePreview: document.getElementById('luauCodePreview'),
  btnCopyLuau: document.getElementById('btnCopyLuau'),
  btnSyncLuauRepo: document.getElementById('btnSyncLuauRepo'),
  exportStatusText: document.getElementById('exportStatusText'),
};

const scopeCtx = el.scopeCanvas.getContext('2d');

function compileCuePattern(cue) {
  return compileEnvelopeToPwm(cue, {
    scale: state.scale,
    gapOffset: state.gapOffset,
    minPulseMs: state.minPulseMs,
    pwmFrameMs: state.pwmFrameMs,
  });
}

function getActivePattern() {
  return compileCuePattern(state.selectedCue);
}

function updateDiagStrip(lastResult = null, detail = '') {
  const secure = Boolean(window.isSecureContext);
  const apiText = hasVibrateApi ? 'vibrate=YES' : 'vibrate=NO';
  const ctxText = secure ? 'secure=YES' : 'secure=NO (use USB adb reverse -> localhost)';
  const resText = lastResult === null ? 'tap "Test raw 300ms" on S10+' : `last=${String(lastResult)}`;
  el.diagStrip.textContent = `${apiText} | ${ctxText} | ${resText}${detail ? ' | ' + detail : ''}`;
  el.diagStrip.classList.toggle('warn', !hasVibrateApi || !secure || lastResult === false);
}

function runLocalVibrate(pattern) {
  if (!hasVibrateApi) {
    updateDiagStrip(false, 'API unsupported in this browser');
    return false;
  }
  try {
    const ok = navigator.vibrate(pattern);
    updateDiagStrip(ok, Array.isArray(pattern) ? `len=${pattern.length}` : `${pattern}ms`);
    return ok;
  } catch (err) {
    updateDiagStrip(false, err?.message || 'error');
    return false;
  }
}

function drawOscilloscope(progress = -1) {
  const pattern = getActivePattern();
  const totalMs = Math.max(1, pattern.reduce((a, b) => a + b, 0));
  const w = el.scopeCanvas.width;
  const h = el.scopeCanvas.height;

  scopeCtx.clearRect(0, 0, w, h);

  // Hairline grid
  scopeCtx.strokeStyle = 'rgba(156, 180, 196, 0.14)';
  scopeCtx.lineWidth = 1;
  for (let x = 32; x < w; x += 64) {
    scopeCtx.beginPath();
    scopeCtx.moveTo(x, 0);
    scopeCtx.lineTo(x, h);
    scopeCtx.stroke();
  }

  const yLow = h * 0.8;
  const yHigh = h * 0.2;
  const padX = 24;
  const drawW = w - padX * 2;

  scopeCtx.beginPath();
  scopeCtx.moveTo(padX, yLow);
  scopeCtx.lineTo(w - padX, yLow);
  scopeCtx.stroke();

  // Layer 1: Smooth target PS5 DualSense envelope curve (amber)
  if (Array.isArray(state.selectedCue.keyframes) && state.selectedCue.keyframes.length > 1) {
    scopeCtx.beginPath();
    const steps = 96;
    for (let i = 0; i <= steps; i += 1) {
      const tNorm = i / steps;
      const amp = sampleEnvelope(state.selectedCue.keyframes, tNorm);
      const px = padX + tNorm * drawW;
      const py = yLow - amp * (yLow - yHigh);
      if (i === 0) scopeCtx.moveTo(px, py);
      else scopeCtx.lineTo(px, py);
    }
    scopeCtx.strokeStyle = '#FACC15';
    scopeCtx.lineWidth = 2;
    scopeCtx.stroke();
  }

  // Layer 2: Compiled S10+ LRA PWM pulse bars (cyan)
  const isFiring = progress >= 0 && progress <= 1;
  scopeCtx.strokeStyle = isFiring ? '#7DD3FC' : '#38BDF8';
  scopeCtx.lineWidth = isFiring ? 2.5 : 1.75;
  scopeCtx.beginPath();

  let x = padX;
  scopeCtx.moveTo(x, yLow);
  pattern.forEach((ms, idx) => {
    const segW = (ms / totalMs) * drawW;
    const isHigh = idx % 2 === 0;
    const y = isHigh ? yHigh + 10 : yLow;
    scopeCtx.lineTo(x, y);
    if (isHigh) {
      scopeCtx.fillStyle = isFiring ? 'rgba(56, 189, 248, 0.28)' : 'rgba(56, 189, 248, 0.14)';
      scopeCtx.fillRect(x, yHigh + 10, segW, yLow - (yHigh + 10));
    }
    scopeCtx.lineTo(x + segW, y);
    x += segW;
  });
  scopeCtx.lineTo(x, yLow);
  scopeCtx.stroke();

  if (isFiring) {
    const headX = padX + progress * drawW;
    scopeCtx.strokeStyle = '#E7F1F8';
    scopeCtx.lineWidth = 2;
    scopeCtx.beginPath();
    scopeCtx.moveTo(headX, 10);
    scopeCtx.lineTo(headX, h - 10);
    scopeCtx.stroke();
  }

  scopeCtx.fillStyle = '#7C96A8';
  scopeCtx.font = '12px "IBM Plex Mono", monospace';
  scopeCtx.fillText('0 ms', padX, h - 6);
  const endLabel = `${totalMs} ms`;
  const textW = scopeCtx.measureText(endLabel).width;
  scopeCtx.fillText(endLabel, w - padX - textW, h - 6);
}

function animatePlayhead(durationMs) {
  if (state.playheadRaf) {
    cancelAnimationFrame(state.playheadRaf);
  }
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (reduceMotion) {
    drawOscilloscope(0.5);
    setTimeout(() => drawOscilloscope(-1), Math.min(durationMs, 300));
    return;
  }

  state.playheadStart = performance.now();
  state.playheadDuration = Math.max(120, durationMs);

  const step = (now) => {
    const elapsed = now - state.playheadStart;
    const progress = elapsed / state.playheadDuration;
    if (progress < 1) {
      drawOscilloscope(progress);
      state.playheadRaf = requestAnimationFrame(step);
    } else {
      state.playheadRaf = null;
      drawOscilloscope(-1);
    }
  };
  state.playheadRaf = requestAnimationFrame(step);
}

function updateHeaderAndKpis() {
  const pattern = getActivePattern();
  const totalMs = pattern.reduce((a, b) => a + b, 0);
  const bursts = Math.ceil(pattern.length / 2);

  el.scopeCueName.textContent = state.selectedCue.name;
  el.scopeCueNotes.textContent = state.selectedCue.notes;
  el.scopeCueGroup.textContent = state.selectedCue.group;
  const preview = pattern.length > 10 ? `${pattern.slice(0, 10).join(', ')}, ... (${pattern.length})` : pattern.join(', ');
  el.scopePatternReadout.textContent = `[${preview}]`;

  el.kpiDurationValue.textContent = `${totalMs} ms`;
  el.kpiBurstValue.textContent = `${bursts} ${bursts === 1 ? 'burst' : 'bursts'}`;
  el.kpiVibrateSub.textContent = hasVibrateApi
    ? state.armed
      ? 'LRA motor armed'
      : 'LRA ready (tap Arm)'
    : 'No local motor (WS relay)';

  el.firePrimaryLabel.textContent =
    state.role === 'pc' && state.syncEnabled && state.wsConnected
      ? 'Send HD pulse to S10+'
      : 'Fire HD pulse now';

  if (el.luauCodePreview) {
    el.luauCodePreview.textContent = buildSingleCueLuau(state.selectedCue, state.scale);
  }
}

function renderCueTable() {
  const query = state.searchQuery.trim().toLowerCase();
  const filtered = HAPTIC_PRESETS.filter((cue) => {
    const groupMatch = state.activeGroup === 'All' || cue.group === state.activeGroup;
    if (!groupMatch) return false;
    if (!query) return true;
    return (
      cue.name.toLowerCase().includes(query) ||
      cue.profile.toLowerCase().includes(query) ||
      cue.group.toLowerCase().includes(query)
    );
  });

  el.cueCountLabel.textContent = `${filtered.length} ${filtered.length === 1 ? 'cue' : 'cues'}`;

  if (filtered.length === 0) {
    el.cueTableWrap.classList.add('hidden');
    el.cueEmptyState.classList.remove('hidden');
    return;
  }

  el.cueTableWrap.classList.remove('hidden');
  el.cueEmptyState.classList.add('hidden');
  el.cueTableBody.innerHTML = '';

  filtered.forEach((cue) => {
    const pat = compileCuePattern(cue);
    const total = pat.reduce((a, b) => a + b, 0);
    const bursts = Math.ceil(pat.length / 2);

    const tr = document.createElement('tr');
    tr.className = 'cue-row' + (cue.id === state.selectedCue.id ? ' selected' : '');
    tr.dataset.cueId = cue.id;
    tr.innerHTML = `
      <td class="sticky-col">
        <div class="cue-name">${cue.name}</div>
        <div class="cue-profile">${cue.profile}</div>
      </td>
      <td>${cue.group}</td>
      <td class="num mono">${bursts}</td>
      <td class="num mono">${total} ms</td>
      <td class="num"><button type="button" class="fire-mini" data-test-id="${cue.id}">Test</button></td>
    `;

    tr.addEventListener('click', () => {
      selectCue(cue);
      triggerCue(cue);
    });

    el.cueTableBody.appendChild(tr);
  });
}

function selectCue(cue) {
  state.selectedCue = cue;
  updateHeaderAndKpis();
  drawOscilloscope(-1);
  renderCueTable();
}

function appendLog(cueName, sourceLabel, totalMs) {
  const timeStr = new Date().toTimeString().slice(0, 8);
  state.logs.unshift({ cueName, sourceLabel, totalMs, timeStr });
  if (state.logs.length > 8) state.logs.pop();
  renderLogs();
}

function renderLogs() {
  el.triggerLogList.innerHTML = '';
  if (state.logs.length === 0) {
    el.triggerLogList.innerHTML = '<li class="log-empty">No triggers yet. Click any cue to test.</li>';
    return;
  }
  state.logs.forEach((item) => {
    const li = document.createElement('li');
    li.className = 'log-item';
    li.innerHTML = `
      <span>${item.cueName}</span>
      <span class="mono muted-text">${item.sourceLabel} / ${item.totalMs} ms / ${item.timeStr}</span>
    `;
    el.triggerLogList.appendChild(li);
  });
}

function sendWs(payload) {
  if (state.ws && state.ws.readyState === WebSocket.OPEN) {
    state.ws.send(JSON.stringify(payload));
  }
}

function triggerCue(cue, { fromRemote = false, remotePattern = null, remoteSource = null } = {}) {
  const pattern = remotePattern || compileCuePattern(cue);
  const totalMs = pattern.reduce((a, b) => a + b, 0);

  runLocalVibrate(pattern);
  fireGamepadDualRumble(cue, totalMs);
  playDualSenseSynth(cue, totalMs, state.audioEnabled);
  animatePlayhead(totalMs);

  const source = fromRemote
    ? `From ${remoteSource || 'Peer'}`
    : state.syncEnabled && state.wsConnected
      ? 'Local + WS'
      : 'Local';
  appendLog(cue.name, source, totalMs);

  if (!fromRemote && state.syncEnabled && state.wsConnected) {
    sendWs({
      type: 'trigger',
      cueId: cue.id,
      cueName: cue.name,
      pattern,
    });
  }
}

function stopMotor({ broadcastStop = true } = {}) {
  clearInterval(state.loopTimer);
  state.loopTimer = null;
  if (state.loopEnabled) {
    state.loopEnabled = false;
    el.swLoop.setAttribute('aria-checked', 'false');
  }
  endAdaptiveHold(false);
  if (hasVibrateApi) {
    try {
      navigator.vibrate(0);
    } catch (_) {}
  }
  if (state.playheadRaf) {
    cancelAnimationFrame(state.playheadRaf);
    state.playheadRaf = null;
  }
  drawOscilloscope(-1);

  if (broadcastStop && state.syncEnabled && state.wsConnected) {
    sendWs({ type: 'stop' });
  }
}

function startAdaptiveHold() {
  if (state.holdActive) return;
  state.holdActive = true;
  state.holdTension = 0.08;
  el.btnAdaptiveHold.classList.add('holding');

  const stepTick = () => {
    if (!state.holdActive) return;
    state.holdTension = Math.min(1, state.holdTension + 0.08);
    const pct = Math.round(state.holdTension * 100);
    el.triggerTensionText.textContent = `${pct}%`;
    el.triggerTensionBar.style.width = `${pct}%`;

    const pulseMs = Math.round(state.minPulseMs + state.holdTension * 10);
    runLocalVibrate([pulseMs]);
    playTriggerTickAudio(state.holdTension, state.audioEnabled, false);
    if (state.syncEnabled && state.wsConnected) {
      sendWs({
        type: 'trigger',
        cueId: 'AdaptiveTick',
        cueName: `R2 Tension ${pct}%`,
        pattern: [pulseMs],
      });
    }

    const nextInterval = Math.round(115 - state.holdTension * 68);
    state.holdTimer = setTimeout(stepTick, nextInterval);
  };

  stepTick();
}

function endAdaptiveHold(fireSnap = true) {
  if (!state.holdActive) return;
  const finalTension = state.holdTension;
  state.holdActive = false;
  clearTimeout(state.holdTimer);
  state.holdTimer = null;
  el.btnAdaptiveHold.classList.remove('holding');

  if (fireSnap && finalTension >= 0.25) {
    const snapPattern = [
      Math.round(18 + finalTension * 24),
      12,
      Math.round(10 + finalTension * 14),
      14,
      8,
    ];
    runLocalVibrate(snapPattern);
    playTriggerTickAudio(finalTension, state.audioEnabled, true);
    appendLog('Adaptive R2 Snap', state.syncEnabled && state.wsConnected ? 'Local + WS' : 'Local', snapPattern.reduce((a, b) => a + b, 0));
    if (state.syncEnabled && state.wsConnected) {
      sendWs({
        type: 'trigger',
        cueId: 'AdaptiveSnap',
        cueName: 'Adaptive R2 Snap',
        pattern: snapPattern,
      });
    }
  }

  state.holdTension = 0;
  el.triggerTensionText.textContent = '0%';
  el.triggerTensionBar.style.width = '0%';
}

function renderPeers() {
  el.peerList.innerHTML = '';
  if (state.peers.length === 0) {
    el.peerList.innerHTML = '<li class="log-empty">Waiting for peers...</li>';
    return;
  }
  state.peers.forEach((peer) => {
    const li = document.createElement('li');
    li.className = 'peer-item';
    const statusText =
      peer.role === 'phone'
        ? peer.armed
          ? 'Armed'
          : 'Tap Arm on phone'
        : 'Controller';
    const cls = peer.role === 'phone' && !peer.armed ? 'peer-status unarmed' : 'peer-status';
    li.innerHTML = `
      <span>${peer.label}</span>
      <span class="${cls} mono">${statusText}</span>
    `;
    el.peerList.appendChild(li);
  });
}

function updatePresenceUi(payload) {
  state.peers = payload.clients || [];
  const phones = payload.phones || 0;
  const pcs = payload.pcs || 0;

  if (phones > 0) {
    el.kpiLinkValue.textContent = `${phones} Phone Linked`;
    el.kpiLinkValue.className = 'kpi-value ok';
  } else if (state.wsConnected) {
    el.kpiLinkValue.textContent = 'Hub Ready';
    el.kpiLinkValue.className = 'kpi-value warn';
  }
  el.kpiLinkSub.textContent = `${phones} phone / ${pcs} PC`;
  renderPeers();
}

function connectWebSocket() {
  if (state.ws && (state.ws.readyState === WebSocket.OPEN || state.ws.readyState === WebSocket.CONNECTING)) {
    return;
  }

  const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
  const wsUrl = `${proto}//${location.host}/ws`;

  try {
    const ws = new WebSocket(wsUrl);
    state.ws = ws;

    ws.addEventListener('open', () => {
      state.wsConnected = true;
      el.offlineBanner.classList.add('hidden');
      sendWs({
        type: 'hello',
        role: state.role,
        label: state.deviceLabel,
        canVibrate: hasVibrateApi,
        armed: state.armed,
      });
      updateHeaderAndKpis();

      clearInterval(state.pingTimer);
      state.pingTimer = setInterval(() => {
        sendWs({ type: 'ping', ts: performance.now() });
      }, 2500);
      sendWs({ type: 'ping', ts: performance.now() });
    });

    ws.addEventListener('message', (event) => {
      let msg;
      try {
        msg = JSON.parse(event.data);
      } catch (_) {
        return;
      }

      if (msg.type === 'welcome' || msg.type === 'presence') {
        updatePresenceUi(msg);
      } else if (msg.type === 'pong') {
        const rtt = Math.max(1, Math.round(performance.now() - Number(msg.ts || 0)));
        state.latencyMs = rtt;
        el.kpiLatencyValue.textContent = `${rtt} ms`;
        el.kpiLatencySub.textContent = 'WebSocket RTT';
      } else if (msg.type === 'trigger' && msg.event) {
        if (msg.event.cueId === 'AdaptiveTick') {
          runLocalVibrate(msg.event.pattern);
          playTriggerTickAudio(0.6, state.audioEnabled, false);
          return;
        }
        const found = HAPTIC_PRESETS.find((c) => c.id === msg.event.cueId) || {
          id: msg.event.cueId,
          name: msg.event.cueName,
          group: 'Custom',
          profile: 'Remote sync pattern',
          rawPattern: msg.event.pattern,
          durationMs: msg.event.totalMs,
          notes: `Synced from ${msg.event.fromLabel}.`,
          synth: { subHz: 75, pitchDrop: 0.45, noiseMix: 0.2, noiseFreq: 900, metalHz: 0 },
        };
        state.selectedCue = found;
        updateHeaderAndKpis();
        renderCueTable();
        triggerCue(found, {
          fromRemote: true,
          remotePattern: msg.event.pattern,
          remoteSource: msg.event.fromLabel,
        });
      } else if (msg.type === 'stop') {
        stopMotor({ broadcastStop: false });
      }
    });

    ws.addEventListener('close', () => {
      state.wsConnected = false;
      clearInterval(state.pingTimer);
      el.offlineBanner.classList.remove('hidden');
      el.kpiLinkValue.textContent = 'Offline';
      el.kpiLinkValue.className = 'kpi-value warn';
      el.kpiLatencyValue.textContent = '-- ms';
      updateHeaderAndKpis();

      clearTimeout(state.reconnectTimer);
      state.reconnectTimer = setTimeout(connectWebSocket, 3000);
    });

    ws.addEventListener('error', () => {
      ws.close();
    });
  } catch (_) {
    el.offlineBanner.classList.remove('hidden');
  }
}

async function loadServerInfo() {
  try {
    const res = await fetch('/api/info', { cache: 'no-store' });
    if (!res.ok) throw new Error('HTTP ' + res.status);
    const info = await res.json();
    el.serverPortTag.textContent = `:${info.port}`;
    el.adbCmdText.textContent = info.adbCommand;

    el.lanUrlList.innerHTML = '';
    if (Array.isArray(info.lanUrls) && info.lanUrls.length > 0) {
      info.lanUrls.forEach((item) => {
        const div = document.createElement('div');
        div.textContent = `${item.url} (${item.iface})`;
        el.lanUrlList.appendChild(div);
      });
    } else {
      el.lanUrlList.textContent = info.localhostUrl;
    }

    el.infoSkeleton.classList.add('hidden');
    el.infoContent.classList.remove('hidden');
  } catch (_) {
    el.infoSkeleton.classList.add('hidden');
    el.infoContent.classList.remove('hidden');
    el.lanUrlList.textContent = location.origin;
  }
}

function setRole(nextRole) {
  state.role = nextRole;
  state.deviceLabel = nextRole === 'phone' ? 'Samsung S10+' : 'PC Studio';
  el.rolePcBtn.setAttribute('aria-pressed', String(nextRole === 'pc'));
  el.rolePhoneBtn.setAttribute('aria-pressed', String(nextRole === 'phone'));
  sendWs({
    type: 'hello',
    role: state.role,
    label: state.deviceLabel,
    canVibrate: hasVibrateApi,
    armed: state.armed,
  });
  updateHeaderAndKpis();
}

function wireEvents() {
  el.rolePcBtn.addEventListener('click', () => setRole('pc'));
  el.rolePhoneBtn.addEventListener('click', () => setRole('phone'));

  el.btnReconnect.addEventListener('click', () => connectWebSocket());
  el.kpiDeviceCard.addEventListener('click', () => {
    el.connectPanel.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  });

  el.btnFirePrimary.addEventListener('click', () => triggerCue(state.selectedCue));
  el.btnStopMotor.addEventListener('click', () => stopMotor({ broadcastStop: true }));

  el.btnRawDiag.addEventListener('click', () => {
    const ok = runLocalVibrate(300);
    playTriggerTickAudio(1.0, state.audioEnabled, true);
    if (!ok && !window.isSecureContext) {
      updateDiagStrip(false, 'Blocked on HTTP LAN. Use USB adb reverse or Samsung Internet.');
    }
  });

  el.btnArmPhone.addEventListener('click', () => {
    state.armed = true;
    runLocalVibrate([40, 30, 60]);
    playTriggerTickAudio(0.8, state.audioEnabled, true);
    sendWs({ type: 'arm', armed: true });
    el.armPhoneLabel.textContent = 'S10+ haptics armed';
    updateHeaderAndKpis();
    setTimeout(() => {
      el.armPhoneLabel.textContent = 'Arm S10+ haptics';
    }, 1800);
  });

  el.btnAdaptiveHold.addEventListener('pointerdown', (e) => {
    e.preventDefault();
    try {
      el.btnAdaptiveHold.setPointerCapture(e.pointerId);
    } catch (_) {}
    startAdaptiveHold();
  });
  el.btnAdaptiveHold.addEventListener('pointerup', () => endAdaptiveHold(true));
  el.btnAdaptiveHold.addEventListener('pointercancel', () => endAdaptiveHold(false));
  el.btnAdaptiveHold.addEventListener('contextmenu', (e) => e.preventDefault());

  document.querySelectorAll('.chip').forEach((chip) => {
    chip.addEventListener('click', () => {
      state.activeGroup = chip.dataset.group || 'All';
      document.querySelectorAll('.chip').forEach((c) => {
        c.setAttribute('aria-pressed', String(c === chip));
      });
      renderCueTable();
    });
  });

  el.cueSearch.addEventListener('input', (e) => {
    state.searchQuery = e.target.value;
    renderCueTable();
  });

  el.btnResetFilters.addEventListener('click', () => {
    state.activeGroup = 'All';
    state.searchQuery = '';
    el.cueSearch.value = '';
    document.querySelectorAll('.chip').forEach((c) => {
      c.setAttribute('aria-pressed', String(c.dataset.group === 'All'));
    });
    renderCueTable();
  });

  const onTuningChange = () => {
    updateHeaderAndKpis();
    drawOscilloscope(-1);
    renderCueTable();
  };

  el.scaleRange.addEventListener('input', (e) => {
    state.scale = Number(e.target.value) / 100;
    el.scaleReadout.textContent = `${e.target.value}%`;
    onTuningChange();
  });

  el.gapRange.addEventListener('input', (e) => {
    state.gapOffset = Number(e.target.value);
    el.gapReadout.textContent = `${state.gapOffset} ms`;
    onTuningChange();
  });

  el.minPulseRange.addEventListener('input', (e) => {
    state.minPulseMs = Number(e.target.value);
    el.minPulseReadout.textContent = `${state.minPulseMs} ms`;
    onTuningChange();
  });

  el.pwmFrameRange.addEventListener('input', (e) => {
    state.pwmFrameMs = Number(e.target.value);
    el.pwmFrameReadout.textContent = `${state.pwmFrameMs} ms`;
    onTuningChange();
  });

  el.swSync.addEventListener('click', () => {
    state.syncEnabled = !state.syncEnabled;
    el.swSync.setAttribute('aria-checked', String(state.syncEnabled));
    updateHeaderAndKpis();
  });

  el.swAudio.addEventListener('click', () => {
    state.audioEnabled = !state.audioEnabled;
    el.swAudio.setAttribute('aria-checked', String(state.audioEnabled));
  });

  el.swLoop.addEventListener('click', () => {
    state.loopEnabled = !state.loopEnabled;
    el.swLoop.setAttribute('aria-checked', String(state.loopEnabled));
    clearInterval(state.loopTimer);
    if (state.loopEnabled) {
      triggerCue(state.selectedCue);
      const total = getActivePattern().reduce((a, b) => a + b, 0);
      state.loopTimer = setInterval(() => {
        triggerCue(state.selectedCue);
      }, Math.max(700, total + 380));
    }
  });

  el.customForm.addEventListener('submit', (e) => {
    e.preventDefault();
    const raw = el.customPatternInput.value.trim();
    const parts = raw
      .split(',')
      .map((s) => Number(s.trim()))
      .filter((n) => Number.isFinite(n));

    if (!raw || parts.length === 0 || parts.some((n) => n < 4 || n > 2000)) {
      el.customPatternError.textContent = 'Enter comma-separated milliseconds between 4 and 2000 (example: 20, 12, 60).';
      el.customPatternError.classList.remove('hidden');
      return;
    }

    el.customPatternError.classList.add('hidden');
    // Reset global tuning sliders so manual millisecond entries play 1:1 as typed.
    state.scale = 1.0;
    state.gapOffset = 0;
    el.scaleRange.value = '100';
    el.scaleReadout.textContent = '100%';
    el.gapRange.value = '0';
    el.gapReadout.textContent = '0 ms';

    const customCue = {
      id: 'CustomPattern',
      name: 'Custom Pattern',
      group: 'Custom',
      profile: 'Manual ms input',
      rawPattern: parts,
      durationMs: parts.reduce((a, b) => a + b, 0),
      synth: { subHz: 75, pitchDrop: 0.45, noiseMix: 0.25, noiseFreq: 1000, metalHz: 0 },
      notes: 'Custom millisecond pattern entered from Signal Tuning.',
    };
    state.selectedCue = customCue;
    updateHeaderAndKpis();
    drawOscilloscope(-1);
    triggerCue(customCue);
  });

  el.btnCopyAdb.addEventListener('click', async () => {
    const text = el.adbCmdText.textContent || '';
    try {
      await navigator.clipboard.writeText(text);
      el.btnCopyAdb.textContent = 'Copied';
      setTimeout(() => {
        el.btnCopyAdb.textContent = 'Copy';
      }, 1500);
    } catch (_) {
      el.btnCopyAdb.textContent = 'Select manually';
      setTimeout(() => {
        el.btnCopyAdb.textContent = 'Copy';
      }, 1500);
    }
  });

  el.btnClearLog.addEventListener('click', () => {
    state.logs = [];
    renderLogs();
  });

  el.btnCopyLuau.addEventListener('click', async () => {
    const code = buildSingleCueLuau(state.selectedCue, state.scale);
    try {
      await navigator.clipboard.writeText(code);
      el.btnCopyLuau.textContent = 'Copied Luau';
      setTimeout(() => {
        el.btnCopyLuau.textContent = 'Copy cue Luau';
      }, 1500);
    } catch (_) {
      el.btnCopyLuau.textContent = 'Copy failed';
      setTimeout(() => {
        el.btnCopyLuau.textContent = 'Copy cue Luau';
      }, 1500);
    }
  });

  el.btnSyncLuauRepo.addEventListener('click', async () => {
    el.exportStatusText.classList.remove('hidden', 'err');
    el.exportStatusText.textContent = 'Writing src/shared/HapticPresets.luau...';
    try {
      const moduleCode = buildHapticPresetsModuleLuau(HAPTIC_PRESETS, state.scale);
      const res = await fetch('/api/export-luau', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ content: moduleCode }),
      });
      const data = await res.json();
      if (!res.ok || !data.ok) {
        throw new Error(data.error || `HTTP ${res.status}`);
      }
      el.exportStatusText.textContent = `Saved ${data.path} (${data.bytes} bytes)`;
    } catch (err) {
      el.exportStatusText.classList.add('err');
      el.exportStatusText.textContent = `Export failed: ${err?.message || 'unknown error'}`;
    }
  });

  window.addEventListener('keydown', (e) => {
    const tag = (e.target && e.target.tagName) || '';
    if (tag === 'INPUT' || tag === 'TEXTAREA') return;
    if (e.code === 'Space') {
      e.preventDefault();
      triggerCue(state.selectedCue);
    } else if (e.code === 'Escape') {
      stopMotor({ broadcastStop: true });
    }
  });
}

// Initialize UI
el.rolePcBtn.setAttribute('aria-pressed', String(state.role === 'pc'));
el.rolePhoneBtn.setAttribute('aria-pressed', String(state.role === 'phone'));
wireEvents();
updateHeaderAndKpis();
updateDiagStrip(null);
renderCueTable();
drawOscilloscope(-1);
loadServerInfo();
connectWebSocket();
