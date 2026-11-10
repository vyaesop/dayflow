/**
 * The SCIM filter subset IdPs actually send when provisioning (RFC 7644
 * §3.4.2.2): a single `attr eq "value"` comparison. Okta and Entra ID only
 * use `userName eq`, `externalId eq`, `emails[type eq "work"].value eq` and
 * `displayName eq`. Anything else is refused with `invalidFilter`.
 */
export interface ScimFilter {
  attribute: string;
  value: string;
}

export class ScimFilterError extends Error {}

export function parseScimFilter(raw: string | undefined): ScimFilter | null {
  if (!raw || !raw.trim()) return null;
  const m = /^\s*([A-Za-z][\w.:]*(?:\[[^\]]*\])?(?:\.[A-Za-z]\w*)?)\s+eq\s+"((?:[^"\\]|\\.)*)"\s*$/i.exec(raw);
  if (!m) throw new ScimFilterError(`Unsupported filter: ${raw}`);
  const attribute = m[1].replace(/\[[^\]]*\]/, '').toLowerCase();
  return { attribute, value: m[2].replace(/\\(.)/g, '$1') };
}

/** SCIM booleans arrive as JSON booleans (Okta) or as "True"/"False" strings (Entra ID). */
export function scimBool(value: unknown): boolean | undefined {
  if (typeof value === 'boolean') return value;
  if (typeof value === 'string') {
    if (value.toLowerCase() === 'true') return true;
    if (value.toLowerCase() === 'false') return false;
  }
  return undefined;
}

export interface PatchOp {
  op: string;
  path?: string;
  value?: unknown;
}

/**
 * Flattens PATCH operations into (op, path, value) triples: a path-less op
 * with an object value (`{op:"replace", value:{active:false}}`, Okta) becomes
 * one triple per key.
 */
export function flattenPatchOps(ops: PatchOp[]): Array<{ op: 'add' | 'replace' | 'remove'; path: string; value: unknown }> {
  const out: Array<{ op: 'add' | 'replace' | 'remove'; path: string; value: unknown }> = [];
  for (const raw of ops) {
    const op = String(raw.op ?? '').toLowerCase();
    if (op !== 'add' && op !== 'replace' && op !== 'remove') throw new ScimFilterError(`Unsupported op: ${raw.op}`);
    if (raw.path) {
      out.push({ op, path: raw.path, value: raw.value });
    } else if (raw.value && typeof raw.value === 'object' && !Array.isArray(raw.value)) {
      for (const [k, v] of Object.entries(raw.value as Record<string, unknown>)) {
        if (k === 'name' && v && typeof v === 'object') {
          for (const [nk, nv] of Object.entries(v as Record<string, unknown>)) out.push({ op, path: `name.${nk}`, value: nv });
        } else {
          out.push({ op, path: k, value: v });
        }
      }
    } else {
      throw new ScimFilterError('A PATCH operation without a path needs an object value');
    }
  }
  return out;
}
