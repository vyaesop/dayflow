import { createVerify, generateKeyPairSync } from 'node:crypto';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { parseServiceAccount } from '../../config/fcm-account';
import { PushService, serviceAccountAssertion } from './push.service';

const { privateKey, publicKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  publicKeyEncoding: { type: 'spki', format: 'pem' },
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
});
const json = JSON.stringify({ project_id: 'demo', client_email: 'push@demo.test', private_key: privateKey, token_uri: 'https://token.test/' });

function service(devices: Array<{ id: string; fcmToken: string }>, raw: string | undefined = json) {
  const deleted = vi.fn(async () => undefined);
  const db = {
    select: () => ({ from: () => ({ where: async () => devices }) }),
    delete: () => ({ where: deleted }),
  };
  const push = new PushService(db as never, { get: () => raw } as never);
  return { push, deleted };
}

/** Answers per device token; the OAuth endpoint always succeeds. */
function stubFetch(answers: Record<string, [number, string]>) {
  const mock = vi.fn(async (url: string, init: { body: unknown }) => {
    if (url === 'https://token.test/') return new Response(JSON.stringify({ access_token: 'at', expires_in: 3600 }));
    const [status, body] = answers[JSON.parse(String(init.body)).message.fid];
    return new Response(body, { status });
  });
  vi.stubGlobal('fetch', mock);
  return mock;
}

const message = { title: 'T', body: 'B', data: { itemId: 'i1' } };
afterEach(() => vi.unstubAllGlobals());

describe('parseServiceAccount', () => {
  it('reads raw and base64 JSON, unescaping the key', () => {
    expect(parseServiceAccount(json)?.projectId).toBe('demo');
    expect(parseServiceAccount(Buffer.from(json).toString('base64'))?.clientEmail).toBe('push@demo.test');
    expect(parseServiceAccount('{"project_id":"p","client_email":"e","private_key":"a\\\\nb"}')?.privateKey).toBe('a\nb');
    expect(parseServiceAccount('nonsense')).toBeNull();
    expect(parseServiceAccount('{"project_id":"p"}')).toBeNull();
  });
});

describe('PushService', () => {
  it('signs an assertion Google can verify', () => {
    const [head, claims, signature] = serviceAccountAssertion(parseServiceAccount(json)!, 1_000_000).split('.');
    expect(createVerify('RSA-SHA256').update(`${head}.${claims}`).verify(publicKey, signature, 'base64url')).toBe(true);
    expect(JSON.parse(Buffer.from(claims, 'base64url').toString())).toMatchObject({ iss: 'push@demo.test', aud: 'https://token.test/', iat: 1000, exp: 4600 });
  });

  it('is off without credentials and sends nothing', async () => {
    const mock = stubFetch({});
    const { push } = service([{ id: '1', fcmToken: 'a' }], '');
    expect(push.enabled).toBe(false);
    await push.send('u', message);
    expect(mock).not.toHaveBeenCalled();
  });

  it('forgets devices FCM reports as gone and reuses the access token', async () => {
    const mock = stubFetch({ a: [200, '{}'], b: [404, 'UNREGISTERED'] });
    const { push, deleted } = service([{ id: '1', fcmToken: 'a' }, { id: '2', fcmToken: 'b' }]);
    await push.send('u', message);
    await push.send('u', message);
    expect(deleted).toHaveBeenCalledTimes(2);
    expect(mock.mock.calls.filter(([url]) => url === 'https://token.test/')).toHaveLength(1);
  });

  it('retries only when nobody was reached', async () => {
    stubFetch({ a: [200, '{}'], b: [503, ''] });
    await expect(service([{ id: '1', fcmToken: 'a' }, { id: '2', fcmToken: 'b' }]).push.send('u', message)).resolves.toBeUndefined();
    await expect(service([{ id: '2', fcmToken: 'b' }]).push.send('u', message)).rejects.toThrow('Push delivery failed');
  });
});
