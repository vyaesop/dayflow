import WebSocket from 'ws';
import { apiUrl } from './client';

/** A realtime connection that records every frame it receives. */
export interface Live {
  socket: WebSocket;
  frames: Array<Record<string, any>>;
  send: (message: Record<string, unknown>) => void;
  /** Resolves with the first frame (seen so far or arriving later) matching `predicate`. */
  waitFor: (predicate: (frame: Record<string, any>) => boolean, timeoutMs?: number) => Promise<Record<string, any>>;
  /** Subscribes and waits for the server's `subscribed` (or `resync`) answer. */
  subscribe: (boardId: string, sinceSeq?: number) => Promise<Record<string, any>>;
  close: () => Promise<void>;
}

/** Opens `/v1/realtime`, authenticates with the first frame and waits for `ready`. */
export async function connectLive(token: string, clientId?: string): Promise<Live> {
  const socket = new WebSocket(`${apiUrl().replace(/^http/, 'ws')}/v1/realtime`);
  const frames: Array<Record<string, any>> = [];
  const waiters = new Set<{ predicate: (f: Record<string, any>) => boolean; resolve: (f: Record<string, any>) => void }>();

  socket.on('message', (raw) => {
    const frame = JSON.parse(raw.toString()) as Record<string, any>;
    frames.push(frame);
    for (const waiter of [...waiters]) {
      if (waiter.predicate(frame)) {
        waiters.delete(waiter);
        waiter.resolve(frame);
      }
    }
  });

  const waitFor: Live['waitFor'] = (predicate, timeoutMs = 8_000) => {
    const seen = frames.find(predicate);
    if (seen) return Promise.resolve(seen);
    return new Promise((resolve, reject) => {
      const waiter = { predicate, resolve: (f: Record<string, any>) => (clearTimeout(timer), resolve(f)) };
      const timer = setTimeout(() => {
        waiters.delete(waiter);
        reject(new Error(`No matching frame within ${timeoutMs}ms; got ${JSON.stringify(frames.map((f) => f.type))}`));
      }, timeoutMs);
      waiters.add(waiter);
    });
  };

  await new Promise<void>((resolve, reject) => {
    socket.once('open', () => resolve());
    socket.once('error', reject);
  });
  socket.send(JSON.stringify({ action: 'auth', token, ...(clientId ? { clientId } : {}) }));
  await waitFor((f) => f.type === 'ready');

  const live: Live = {
    socket,
    frames,
    send: (message) => socket.send(JSON.stringify(message)),
    waitFor,
    subscribe: (boardId, sinceSeq) => {
      const before = frames.length;
      live.send({ action: 'subscribe', boardId, ...(sinceSeq === undefined ? {} : { sinceSeq }) });
      return waitFor(
        (f) => frames.indexOf(f) >= before && f.boardId === boardId && (f.type === 'subscribed' || f.type === 'resync'),
      );
    },
    close: () =>
      new Promise<void>((resolve) => {
        if (socket.readyState === WebSocket.CLOSED) return resolve();
        socket.once('close', () => resolve());
        socket.close();
      }),
  };
  return live;
}

export const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
