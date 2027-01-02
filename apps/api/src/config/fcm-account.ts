export interface FcmServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
  /** Where OAuth tokens come from; Google's endpoint unless the file says otherwise. */
  tokenUri: string;
}

/** Reads a Firebase service account file given as raw JSON or base64; null when it is neither. */
export function parseServiceAccount(raw: string): FcmServiceAccount | null {
  const text = raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  try {
    const json = JSON.parse(text) as Record<string, unknown>;
    const { project_id: projectId, client_email: clientEmail, private_key: privateKey, token_uri: tokenUri } = json;
    if (typeof projectId !== 'string' || typeof clientEmail !== 'string' || typeof privateKey !== 'string') return null;
    return {
      projectId,
      clientEmail,
      // Some hosts store the key with literal "\n" sequences.
      privateKey: privateKey.replace(/\\n/g, '\n'),
      tokenUri: typeof tokenUri === 'string' ? tokenUri : 'https://oauth2.googleapis.com/token',
    };
  } catch {
    return null;
  }
}
