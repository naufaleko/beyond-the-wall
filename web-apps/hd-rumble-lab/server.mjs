import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT || 4173);
const HOST = process.env.HOST || '0.0.0.0';
const WS_GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
};

const clients = new Map();
const triggerHistory = [];
let nextClientId = 1;
const startedAt = Date.now();

function getLanAddresses() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal) {
        ips.push({ iface: name, address: net.address });
      }
    }
  }
  return ips;
}

function encodeWsFrame(payloadBuffer, opcode = 0x1) {
  const len = payloadBuffer.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, payloadBuffer]);
}

function sendJson(client, data) {
  if (!client || client.socket.destroyed) return;
  try {
    const payload = Buffer.from(JSON.stringify(data), 'utf8');
    client.socket.write(encodeWsFrame(payload, 0x1));
  } catch (_) {
    // Ignore write errors on closing sockets; close handler cleans up state.
  }
}

function getPresencePayload() {
  const list = [];
  let phones = 0;
  let pcs = 0;
  for (const c of clients.values()) {
    if (c.role === 'phone') phones += 1;
    else pcs += 1;
    list.push({
      id: c.id,
      role: c.role,
      label: c.label,
      armed: c.armed,
      canVibrate: c.canVibrate,
    });
  }
  return {
    type: 'presence',
    total: list.length,
    phones,
    pcs,
    clients: list,
    history: triggerHistory.slice(0, 12),
  };
}

function broadcast(data, excludeId = null) {
  for (const client of clients.values()) {
    if (excludeId !== null && client.id === excludeId) continue;
    sendJson(client, data);
  }
}

function handleWsMessage(client, rawText) {
  let msg;
  try {
    msg = JSON.parse(rawText);
  } catch (_) {
    return;
  }

  if (msg.type === 'hello') {
    client.role = msg.role === 'phone' ? 'phone' : 'pc';
    client.label = String(msg.label || (client.role === 'phone' ? 'Android Phone' : 'PC Studio')).slice(0, 48);
    client.canVibrate = Boolean(msg.canVibrate);
    client.armed = Boolean(msg.armed);
    broadcast(getPresencePayload());
    return;
  }

  if (msg.type === 'arm') {
    client.armed = Boolean(msg.armed);
    broadcast(getPresencePayload());
    return;
  }

  if (msg.type === 'ping') {
    sendJson(client, { type: 'pong', ts: msg.ts, serverTime: Date.now() });
    return;
  }

  if (msg.type === 'trigger') {
    const pattern = Array.isArray(msg.pattern)
      ? msg.pattern.map((v) => Math.max(4, Math.min(2000, Math.round(Number(v) || 0)))).slice(0, 64)
      : [];
    if (pattern.length === 0) return;

    const entry = {
      id: crypto.randomUUID(),
      cueId: String(msg.cueId || 'custom').slice(0, 40),
      cueName: String(msg.cueName || 'Custom Pattern').slice(0, 60),
      pattern,
      totalMs: pattern.reduce((a, b) => a + b, 0),
      fromId: client.id,
      fromLabel: client.label,
      fromRole: client.role,
      timestamp: new Date().toISOString(),
    };

    triggerHistory.unshift(entry);
    if (triggerHistory.length > 24) triggerHistory.pop();

    broadcast({ type: 'trigger', event: entry }, client.id);
    broadcast(getPresencePayload());
    return;
  }

  if (msg.type === 'stop') {
    broadcast({ type: 'stop', fromId: client.id, fromLabel: client.label }, client.id);
  }
}

function attachWebSocket(req, socket) {
  const key = req.headers['sec-websocket-key'];
  if (!key) {
    socket.destroy();
    return;
  }

  const accept = crypto.createHash('sha1').update(key + WS_GUID).digest('base64');
  const headers = [
    'HTTP/1.1 101 Switching Protocols',
    'Upgrade: websocket',
    'Connection: Upgrade',
    `Sec-WebSocket-Accept: ${accept}`,
    '\r\n',
  ];
  socket.write(headers.join('\r\n'));

  const client = {
    id: nextClientId++,
    socket,
    role: 'pc',
    label: 'Connecting...',
    armed: false,
    canVibrate: false,
    buffer: Buffer.alloc(0),
  };
  clients.set(client.id, client);

  sendJson(client, { type: 'welcome', clientId: client.id, ...getPresencePayload() });

  socket.on('data', (chunk) => {
    client.buffer = Buffer.concat([client.buffer, chunk]);

    while (client.buffer.length >= 2) {
      const first = client.buffer[0];
      const second = client.buffer[1];
      const opcode = first & 0x0f;
      const masked = (second & 0x80) !== 0;
      let payloadLen = second & 0x7f;
      let offset = 2;

      if (payloadLen === 126) {
        if (client.buffer.length < 4) return;
        payloadLen = client.buffer.readUInt16BE(2);
        offset = 4;
      } else if (payloadLen === 127) {
        if (client.buffer.length < 10) return;
        const bigLen = client.buffer.readBigUInt64BE(2);
        if (bigLen > 65536n) {
          socket.destroy();
          return;
        }
        payloadLen = Number(bigLen);
        offset = 10;
      }

      const maskLen = masked ? 4 : 0;
      const frameEnd = offset + maskLen + payloadLen;
      if (client.buffer.length < frameEnd) return;

      let payload = client.buffer.subarray(offset + maskLen, frameEnd);
      if (masked) {
        const maskKey = client.buffer.subarray(offset, offset + 4);
        const unmasked = Buffer.alloc(payloadLen);
        for (let i = 0; i < payloadLen; i += 1) {
          unmasked[i] = payload[i] ^ maskKey[i % 4];
        }
        payload = unmasked;
      }

      client.buffer = client.buffer.subarray(frameEnd);

      if (opcode === 0x8) {
        socket.end();
        return;
      }
      if (opcode === 0x9) {
        socket.write(encodeWsFrame(payload, 0xA));
        continue;
      }
      if (opcode === 0x1) {
        handleWsMessage(client, payload.toString('utf8'));
      }
    }
  });

  const cleanup = () => {
    if (clients.delete(client.id)) {
      broadcast(getPresencePayload());
    }
  };

  socket.on('close', cleanup);
  socket.on('error', cleanup);
}

const server = http.createServer((req, res) => {
  const urlObj = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  const pathname = urlObj.pathname;

  if (pathname === '/api/export-luau' && req.method === 'POST') {
    let body = '';
    req.on('data', (chunk) => {
      body += chunk.toString('utf8');
      if (body.length > 131072) {
        req.destroy();
      }
    });
    req.on('end', () => {
      try {
        const parsed = JSON.parse(body || '{}');
        const content = String(parsed.content || '');
        if (!content.startsWith('--!strict')) {
          res.writeHead(400, { 'Content-Type': 'application/json; charset=utf-8' });
          res.end(JSON.stringify({ ok: false, error: 'Payload must start with --!strict' }));
          return;
        }
        const targetPath = path.resolve(__dirname, '..', '..', 'src', 'shared', 'HapticPresets.luau');
        fs.mkdirSync(path.dirname(targetPath), { recursive: true });
        fs.writeFileSync(targetPath, content, 'utf8');
        res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: true, path: 'src/shared/HapticPresets.luau', bytes: Buffer.byteLength(content, 'utf8') }));
      } catch (err) {
        res.writeHead(500, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ ok: false, error: err?.message || 'Export failed' }));
      }
    });
    return;
  }

  if (pathname === '/api/info') {
    const lan = getLanAddresses();
    const presence = getPresencePayload();
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(
      JSON.stringify({
        port: PORT,
        localhostUrl: `http://localhost:${PORT}`,
        adbCommand: `adb reverse tcp:${PORT} tcp:${PORT}`,
        lanUrls: lan.map((item) => ({
          iface: item.iface,
          url: `http://${item.address}:${PORT}`,
        })),
        uptimeSec: Math.floor((Date.now() - startedAt) / 1000),
        clients: presence.total,
        phones: presence.phones,
        pcs: presence.pcs,
      }),
    );
    return;
  }

  const safePath = pathname === '/' ? '/index.html' : pathname;
  const resolved = path.normalize(path.join(__dirname, safePath));
  // Guard against directory traversal outside web-apps/hd-rumble-lab.
  if (!resolved.startsWith(__dirname)) {
    res.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Forbidden');
    return;
  }

  fs.readFile(resolved, (err, content) => {
    if (err) {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('Not found');
      return;
    }
    const ext = path.extname(resolved).toLowerCase();
    res.writeHead(200, {
      'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
      'Cache-Control': 'no-store',
    });
    res.end(content);
  });
});

server.on('upgrade', (req, socket) => {
  const urlObj = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  if (urlObj.pathname !== '/ws') {
    socket.destroy();
    return;
  }
  attachWebSocket(req, socket);
});

server.listen(PORT, HOST, () => {
  const lan = getLanAddresses();
  console.log('');
  console.log('Beyond the Wall - HD Rumble Lab');
  console.log(`Local PC URL : http://localhost:${PORT}`);
  if (lan.length > 0) {
    lan.forEach((item) => {
      console.log(`LAN URL      : http://${item.address}:${PORT} (${item.iface})`);
    });
  }
  console.log(`USB S10+ ADB : adb reverse tcp:${PORT} tcp:${PORT}`);
  console.log('');
});
