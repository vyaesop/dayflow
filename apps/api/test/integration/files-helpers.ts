import { expectStatus, type ApiResponse, type Session } from './client';

/** A fresh board with one item, owned by `session`. */
export async function boardWithItem(session: Session): Promise<{ boardId: string; itemId: string }> {
  const workspaces = expectStatus(await session.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await session.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: 'Files board' }),
    201,
  );
  const full = expectStatus(await session.call('GET', `/v1/boards/${board.body.id}`), 200);
  const item = expectStatus(
    await session.call('POST', `/v1/boards/${board.body.id}/items`, { groupId: full.body.groups[0].id, name: 'With files' }),
    201,
  );
  return { boardId: board.body.id, itemId: item.body.id };
}

/** Multipart upload against any API origin (the shared one, or a spawned one). */
export async function uploadMultipart(
  baseUrl: string,
  token: string,
  path: string,
  file: { name: string; type: string; bytes: Buffer },
  fields: Record<string, string> = {},
): Promise<ApiResponse> {
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) form.append(k, v);
  form.append('file', new Blob([new Uint8Array(file.bytes)], { type: file.type }), file.name);
  const res = await fetch(`${baseUrl}${path}`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}` },
    body: form,
  });
  const text = await res.text();
  let body: unknown = text;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    // keep text
  }
  return { status: res.status, body, headers: res.headers };
}

/** JSON call against any API origin with a bearer token. */
export async function callAt(
  baseUrl: string,
  token: string,
  method: string,
  path: string,
  body?: unknown,
): Promise<ApiResponse> {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      authorization: `Bearer ${token}`,
      ...(body === undefined ? {} : { 'content-type': 'application/json' }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let parsed: unknown = text;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch {
    // keep text
  }
  return { status: res.status, body: parsed, headers: res.headers };
}

/** A minimal valid PNG (1×1, transparent). */
export const PNG_1PX = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  'base64',
);
