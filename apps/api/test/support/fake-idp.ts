/**
 * In-test identity infrastructure: a tiny OIDC provider (discovery, authorize,
 * token with PKCE + client auth, JWKS; RS256 id_tokens from a generated key),
 * a UDP DNS server answering TXT queries, and a HIBP range-API stand-in.
 */
import { createHash, createSign, generateKeyPairSync, randomBytes } from 'node:crypto';
import { createSocket, type Socket } from 'node:dgram';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';

export interface FakeOidc {
  issuer: string;
  clientId: string;
  clientSecret: string;
  /** Who the next /authorize "logs in" as. */
  user: { email: string; name?: string; emailVerified?: boolean };
  /** Overrides applied to the next id_token's claims (e.g. a wrong `aud`). */
  tamper: Record<string, unknown> | null;
  close: () => Promise<void>;
}

export async function startFakeOidc(): Promise<FakeOidc> {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const jwk = { ...(publicKey.export({ format: 'jwk' }) as Record<string, unknown>), kid: 'test-key', use: 'sig', alg: 'RS256' };
  const codes = new Map<string, { nonce: string; challenge: string; redirectUri: string; email: string; name?: string; verified: boolean }>();
  const state: FakeOidc = {
    issuer: '',
    clientId: 'dayflow-test-client',
    clientSecret: randomBytes(16).toString('hex'),
    user: { email: 'nobody@example.test' },
    tamper: null,
    close: async () => undefined,
  };

  const signJwt = (claims: Record<string, unknown>): string => {
    const enc = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');
    const head = `${enc({ alg: 'RS256', kid: 'test-key', typ: 'JWT' })}.${enc(claims)}`;
    return `${head}.${createSign('sha256').update(head).sign(privateKey).toString('base64url')}`;
  };

  const server: Server = createServer((req, res) => {
    const url = new URL(req.url ?? '/', state.issuer);
    const json = (status: number, body: unknown) => {
      res.writeHead(status, { 'content-type': 'application/json' });
      res.end(JSON.stringify(body));
    };
    if (url.pathname === '/.well-known/openid-configuration') {
      return json(200, {
        issuer: state.issuer,
        authorization_endpoint: `${state.issuer}/authorize`,
        token_endpoint: `${state.issuer}/token`,
        jwks_uri: `${state.issuer}/jwks`,
        response_types_supported: ['code'],
        id_token_signing_alg_values_supported: ['RS256'],
        token_endpoint_auth_methods_supported: ['client_secret_basic'],
        code_challenge_methods_supported: ['S256'],
      });
    }
    if (url.pathname === '/jwks') return json(200, { keys: [jwk] });
    if (url.pathname === '/authorize') {
      const p = url.searchParams;
      if (p.get('client_id') !== state.clientId || p.get('code_challenge_method') !== 'S256' || !p.get('nonce')) {
        return json(400, { error: 'invalid_request' });
      }
      const code = randomBytes(16).toString('hex');
      codes.set(code, {
        nonce: p.get('nonce')!,
        challenge: p.get('code_challenge')!,
        redirectUri: p.get('redirect_uri')!,
        email: state.user.email,
        name: state.user.name,
        verified: state.user.emailVerified ?? true,
      });
      res.writeHead(302, { location: `${p.get('redirect_uri')}?code=${code}&state=${encodeURIComponent(p.get('state') ?? '')}` });
      return res.end();
    }
    if (url.pathname === '/token' && req.method === 'POST') {
      let raw = '';
      req.on('data', (c) => (raw += c));
      req.on('end', () => {
        const body = new URLSearchParams(raw);
        const basic = Buffer.from((req.headers.authorization ?? '').replace(/^Basic /, ''), 'base64').toString();
        if (basic !== `${state.clientId}:${state.clientSecret}`) return json(401, { error: 'invalid_client' });
        const entry = codes.get(body.get('code') ?? '');
        codes.delete(body.get('code') ?? '');
        if (!entry || entry.redirectUri !== body.get('redirect_uri')) return json(400, { error: 'invalid_grant' });
        const verifier = body.get('code_verifier') ?? '';
        if (createHash('sha256').update(verifier).digest('base64url') !== entry.challenge) {
          return json(400, { error: 'invalid_grant', error_description: 'PKCE verification failed' });
        }
        const now = Math.floor(Date.now() / 1000);
        const claims = {
          iss: state.issuer,
          sub: `sub-${entry.email}`,
          aud: state.clientId,
          iat: now,
          exp: now + 300,
          nonce: entry.nonce,
          email: entry.email,
          email_verified: entry.verified,
          name: entry.name,
          ...(state.tamper ?? {}),
        };
        state.tamper = null;
        json(200, { access_token: 'at', token_type: 'Bearer', expires_in: 300, id_token: signJwt(claims) });
      });
      return;
    }
    json(404, { error: 'not_found' });
  });
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', () => r()));
  state.issuer = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  state.close = () => new Promise((r) => server.close(() => r()));
  return state;
}

export interface FakeDns {
  address: string;
  records: Map<string, string[]>;
  close: () => Promise<void>;
}

/** Answers TXT queries from `records` (lower-case name → strings); everything else gets an empty NOERROR. */
export async function startFakeDns(): Promise<FakeDns> {
  const records = new Map<string, string[]>();
  const socket: Socket = createSocket('udp4');
  socket.on('message', (msg, rinfo) => {
    let off = 12;
    const labels: string[] = [];
    while (msg[off] !== 0) {
      const len = msg[off];
      labels.push(msg.subarray(off + 1, off + 1 + len).toString('ascii'));
      off += len + 1;
    }
    off += 1;
    const qtype = msg.readUInt16BE(off);
    const questionEnd = off + 4;
    const name = labels.join('.').toLowerCase();
    const answers = qtype === 16 ? (records.get(name) ?? []) : [];
    const header = Buffer.alloc(12);
    msg.copy(header, 0, 0, 2);
    header.writeUInt16BE(0x8180, 2);
    header.writeUInt16BE(1, 4);
    header.writeUInt16BE(answers.length, 6);
    const rrs = answers.map((text) => {
      const data = Buffer.from(text, 'utf8');
      const rr = Buffer.alloc(12);
      rr.writeUInt16BE(0xc00c, 0);
      rr.writeUInt16BE(16, 2);
      rr.writeUInt16BE(1, 4);
      rr.writeUInt32BE(0, 6);
      rr.writeUInt16BE(data.length + 1, 10);
      return Buffer.concat([rr, Buffer.from([data.length]), data]);
    });
    socket.send(Buffer.concat([header, msg.subarray(12, questionEnd), ...rrs]), rinfo.port, rinfo.address);
  });
  await new Promise<void>((r) => socket.bind(0, '127.0.0.1', () => r()));
  return {
    address: `127.0.0.1:${socket.address().port}`,
    records,
    close: () => new Promise((r) => socket.close(() => r())),
  };
}

/** HIBP range API stand-in: `breached` holds full uppercase SHA-1 hashes. */
export async function startFakeHibp(): Promise<{ url: string; breached: Set<string>; close: () => Promise<void> }> {
  const breached = new Set<string>();
  const server = createServer((req, res) => {
    const prefix = /^\/range\/([0-9A-F]{5})$/i.exec(req.url ?? '')?.[1]?.toUpperCase();
    if (!prefix) {
      res.writeHead(404);
      return res.end();
    }
    const lines = [...breached].filter((h) => h.startsWith(prefix)).map((h) => `${h.slice(5)}:42`);
    lines.push('0000000000000000000000000000000000A:0');
    res.writeHead(200, { 'content-type': 'text/plain' });
    res.end(lines.join('\r\n'));
  });
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', () => r()));
  return {
    url: `http://127.0.0.1:${(server.address() as AddressInfo).port}`,
    breached,
    close: () => new Promise((r) => server.close(() => r())),
  };
}
