/**
 * Smoke check for the realtime gateway against a running API.
 *
 * Verifies that an unauthenticated connection is closed (4401), that a
 * subscribed teammate receives board events with a `seq`, that the actor's
 * *other* tab (same user, different client id) receives them too, and that
 * the connection which made the change (matched by `X-Client-Id`) does NOT
 * get its own echo — its UI already applied it optimistically.
 *
 * Usage:
 *   node scripts/realtime-check.mjs <tokenA> <tokenB> <boardId> <groupId>
 *
 * Both tokens must belong to the same account; tokenA performs the mutations.
 * The automated equivalent lives in test/integration/events.int.ts.
 */
import { randomUUID } from 'node:crypto';
import WebSocket from 'ws';

const [tokenA, tokenB, boardId, groupId] = process.argv.slice(2);
if (!tokenA || !tokenB || !boardId || !groupId) {
  console.error('Usage: node scripts/realtime-check.mjs <tokenA> <tokenB> <boardId> <groupId>');
  process.exit(2);
}

const API = process.env.API_BASE_URL ?? 'http://localhost:4000';
const WS = API.replace(/^http/, 'ws');
const received = [];

function connect(token, label, clientId) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`${WS}/v1/realtime`);
    const timer = setTimeout(() => reject(new Error(`${label}: handshake timeout`)), 8000);
    ws.on('open', () => ws.send(JSON.stringify({ action: 'auth', token, clientId })));
    ws.on('message', (raw) => {
      const msg = JSON.parse(raw.toString());
      if (msg.type === 'ready') {
        ws.send(JSON.stringify({ action: 'subscribe', boardId }));
        return;
      }
      if (msg.type === 'subscribed') {
        clearTimeout(timer);
        resolve(ws);
        return;
      }
      received.push({ label, ...msg });
    });
    ws.on('error', (e) => {
      clearTimeout(timer);
      reject(e);
    });
  });
}

async function main() {
  const bad = new WebSocket(`${WS}/v1/realtime`);
  const refused = await new Promise((resolve) => {
    bad.on('open', () => bad.send(JSON.stringify({ action: 'auth', token: 'not-a-jwt' })));
    bad.on('close', (code) => resolve(code === 4401));
    bad.on('error', () => resolve(true));
    setTimeout(() => resolve(false), 7000);
  });
  console.log(`unauthenticated connection refused: ${refused}`);

  const originClientId = `check-a-${randomUUID()}`;
  const a = await connect(tokenA, 'A', originClientId);
  const a2 = await connect(tokenA, 'A2', `check-a2-${randomUUID()}`);
  const b = await connect(tokenB, 'B', `check-b-${randomUUID()}`);
  console.log('three connections subscribed (A, A’s second tab, B)');

  const writeHeaders = { Authorization: `Bearer ${tokenA}`, 'Content-Type': 'application/json', 'X-Client-Id': originClientId };
  const created = await fetch(`${API}/v1/boards/${boardId}/items`, {
    method: 'POST',
    headers: writeHeaders,
    body: JSON.stringify({ groupId, name: 'realtime probe' }),
  });
  const item = await created.json();
  console.log(`A created an item: HTTP ${created.status}`);

  const board = await (
    await fetch(`${API}/v1/boards/${boardId}`, { headers: { Authorization: `Bearer ${tokenA}` } })
  ).json();
  const status = board.columns.find((c) => c.type === 'status');
  if (status?.settings?.labels?.length) {
    await fetch(`${API}/v1/items/${item.id}/columns/${status.id}`, {
      method: 'PUT',
      headers: writeHeaders,
      body: JSON.stringify({ value: { labelId: status.settings.labels[0].id } }),
    });
    console.log('A changed a cell');
  }

  await new Promise((r) => setTimeout(r, 1200));

  const events = (label) => received.filter((f) => f.label === label && typeof f.seq === 'number');
  for (const label of ['B', 'A2', 'A']) {
    const frames = events(label);
    console.log(`${label} received ${frames.length} board event(s): ${frames.map((f) => `${f.type}#${f.seq}`).join(', ')}`);
  }

  a.close();
  a2.close();
  b.close();
  await fetch(`${API}/v1/items/${item.id}`, { method: 'DELETE', headers: { Authorization: `Bearer ${tokenA}` } });

  const gotBoth = (label) =>
    events(label).some((f) => f.type === 'item.created') && events(label).some((f) => f.type === 'cell.changed');
  const ok = refused && gotBoth('B') && gotBoth('A2') && events('A').length === 0;
  console.log(`\nRESULT: ${ok ? 'PASS' : 'FAIL'}`);
  process.exit(ok ? 0 : 1);
}

main().catch((e) => {
  console.error('ERROR', e.message);
  process.exit(1);
});
