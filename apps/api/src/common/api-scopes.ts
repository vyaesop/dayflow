import { applyDecorators, SetMetadata } from '@nestjs/common';
import { ApiExtension } from '@nestjs/swagger';

/**
 * Scopes an API token (`dfp_…` / `dfa_…`) can carry. Session (JWT) callers
 * are never scope-checked — scopes only narrow what a token may do on top of
 * the user's own permissions; they never grant anything the user lacks.
 */
export const API_SCOPES = [
  'boards:read',
  'boards:write',
  'updates:write',
  'webhooks:write',
  'account:read',
  'automations:read',
  'automations:write',
  'teams:write',
  'admin',
] as const;
export type ApiScope = (typeof API_SCOPES)[number];

export const API_SCOPE_DESCRIPTIONS: Record<ApiScope, string> = {
  'boards:read': 'Read workspaces, boards, items, views, activity, files and search',
  'boards:write': 'Create and change boards, groups, columns, items and cells; import and export (implies boards:read)',
  'updates:write': 'Post, edit and react to updates (comments)',
  'webhooks:write': 'Create, change, test and delete webhooks and read their delivery logs',
  'account:read': 'Read the account member list, teams and the token owner profile',
  'automations:read': 'Read automation rules, the recipe catalog and run logs of boards you can see',
  'automations:write': 'Create, change, enable, disable, test and delete automation rules (implies automations:read)',
  'teams:write': 'Create teams and manage team members and owners, within your own team/admin rights',
  admin: 'Everything above plus account administration endpoints (account tokens of admins only)',
};

/**
 * A handler's (or a controller's) scope requirement: one scope, or a
 * read/write pair resolved by HTTP method (GET/HEAD/OPTIONS → read).
 */
export type ScopeRule = ApiScope | { read: ApiScope; write: ApiScope };

export const API_SCOPE_METADATA = 'dayflow:apiTokenScope';

/** OpenAPI extension carrying the rule, used to build the public OpenAPI document. */
export const API_SCOPE_EXTENSION = 'x-dayflow-token-scope';

/**
 * Opens an endpoint (or every endpoint of a controller) to API tokens that
 * hold the given scope. Endpoints without it are closed to tokens — auth,
 * sessions, token management and anything not explicitly published stay
 * session-only. Handler metadata overrides controller metadata.
 */
export function ApiTokenScope(rule: ScopeRule) {
  return applyDecorators(SetMetadata(API_SCOPE_METADATA, rule), ApiExtension(API_SCOPE_EXTENSION, wrap(rule)));
}

/** ApiExtension requires an object value. */
function wrap(rule: ScopeRule): Record<string, string> {
  return typeof rule === 'string' ? { any: rule } : { read: rule.read, write: rule.write };
}

const READ_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

/** The concrete scope a request needs under `rule`. */
export function requiredScope(rule: ScopeRule, method: string): ApiScope {
  if (typeof rule === 'string') return rule;
  return READ_METHODS.has(method.toUpperCase()) ? rule.read : rule.write;
}

/** Write scopes that imply their read counterpart. */
const IMPLIED_READ: Partial<Record<ApiScope, ApiScope>> = {
  'boards:read': 'boards:write',
  'automations:read': 'automations:write',
};

/** Implications: admin ⊇ everything, boards:write ⊇ boards:read, automations:write ⊇ automations:read. */
export function scopeSatisfied(granted: readonly string[], needed: ApiScope): boolean {
  if (granted.includes('admin')) return true;
  if (granted.includes(needed)) return true;
  const writer = IMPLIED_READ[needed];
  return writer !== undefined && granted.includes(writer);
}

export function isApiScope(value: string): value is ApiScope {
  return (API_SCOPES as readonly string[]).includes(value);
}
