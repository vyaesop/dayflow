import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, asc, eq, isNotNull, ne } from 'drizzle-orm';
import { Resolver } from 'node:dns/promises';
import { createHash, X509Certificate } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { ssoConnections, ssoDomains } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { AuditService } from '../security/audit.service';
import { CryptoBox } from '../security/crypto-box';
import { normalizeDomain, recordsContainToken, txtRecordName, txtRecordValue } from './domain-verification';
import { assertFetchableUrl, fetchLimited, UnsafeUrlError } from './net';
import { randomToken, OidcError } from './oidc';
import { OidcService, type OidcClientConfig } from './oidc.service';
import { parseIdpMetadata, SamlValidationError, toPem, type IdpMetadata } from './saml';

export type SsoProtocol = 'oidc' | 'saml';
export type SsoConnection = typeof ssoConnections.$inferSelect;

export interface UpsertSsoInput {
  protocol: SsoProtocol;
  enabled?: boolean;
  enforce?: boolean;
  jitProvisioning?: boolean;
  defaultRole?: 'member' | 'viewer' | 'guest';
  oidcIssuer?: string;
  oidcClientId?: string;
  oidcClientSecret?: string;
  oidcScopes?: string;
  samlMetadataUrl?: string;
  samlMetadataXml?: string;
  samlIdpEntityId?: string;
  samlSsoUrl?: string;
  samlCertificates?: string[];
}

export interface DomainPayload {
  id: string;
  domain: string;
  verified: boolean;
  verifiedAt: string | null;
  lastCheckedAt: string | null;
  txtRecordName: string;
  txtRecordValue: string;
}

export interface SsoConfigPayload {
  configured: boolean;
  protocol: SsoProtocol | null;
  enabled: boolean;
  enforce: boolean;
  jitProvisioning: boolean;
  defaultRole: string;
  oidc: { issuer: string | null; clientId: string | null; hasClientSecret: boolean; scopes: string; redirectUri: string };
  saml: {
    metadataUrl: string | null;
    idpEntityId: string | null;
    ssoUrl: string | null;
    certificates: Array<{ subject: string; notAfter: string; fingerprint256: string }>;
    spEntityId: string;
    acsUrl: string;
    spMetadataUrl: string;
  };
  domains: DomainPayload[];
  updatedAt: string | null;
}

const DEFAULT_SCOPES = 'openid email profile';

/** Per-account SSO configuration and domain claims, managed by account admins. */
@Injectable()
export class SsoConfigService {
  private readonly baseUrl: string | null;
  private readonly strict: boolean;
  private readonly resolver: Resolver;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly box: CryptoBox,
    private readonly audit: AuditService,
    private readonly oidc: OidcService,
    config: ConfigService<Env, true>,
  ) {
    const port = config.get('PORT', { infer: true });
    const production = config.get('NODE_ENV', { infer: true }) === 'production';
    this.baseUrl = config.get('PUBLIC_BASE_URL', { infer: true }) ?? (production ? null : `http://localhost:${port}`);
    this.strict = production;
    this.resolver = new Resolver({ timeout: 5_000, tries: 2 });
    const servers = config.get('SSO_DNS_SERVERS', { infer: true });
    if (servers) this.resolver.setServers(servers.split(',').map((s) => s.trim()).filter(Boolean));
  }

  // ------------------------------------------------------------- endpoints

  publicBase(): string {
    if (!this.baseUrl) throw new ServiceUnavailableException('SSO needs PUBLIC_BASE_URL to be configured on the server.');
    return this.baseUrl;
  }

  oidcRedirectUri(): string {
    return `${this.publicBase()}/v1/auth/sso/oidc/callback`;
  }

  spEntityId(accountId: string): string {
    return `${this.publicBase()}/v1/auth/sso/saml/${accountId}`;
  }

  acsUrl(accountId: string): string {
    return `${this.spEntityId(accountId)}/acs`;
  }

  // ----------------------------------------------------------------- read

  async connection(accountId: string): Promise<SsoConnection | null> {
    const [row] = await this.db.select().from(ssoConnections).where(eq(ssoConnections.accountId, accountId)).limit(1);
    return row ?? null;
  }

  oidcClient(conn: SsoConnection): OidcClientConfig {
    if (!conn.oidcIssuer || !conn.oidcClientIdEnc || !conn.oidcClientSecretEnc) {
      throw new OidcError('not_configured', 'OIDC is not fully configured for this account');
    }
    return {
      issuer: conn.oidcIssuer,
      clientId: this.box.decrypt(conn.oidcClientIdEnc, `oidc-client-id:${conn.accountId}`),
      clientSecret: this.box.decrypt(conn.oidcClientSecretEnc, `oidc-client-secret:${conn.accountId}`),
      scopes: conn.oidcScopes || DEFAULT_SCOPES,
      redirectUri: this.oidcRedirectUri(),
    };
  }

  samlIdp(conn: SsoConnection): IdpMetadata {
    if (!conn.samlIdpEntityId || !conn.samlSsoUrl || conn.samlCertificates.length === 0) {
      throw new SamlValidationError('not_configured', 'SAML is not fully configured for this account');
    }
    return { entityId: conn.samlIdpEntityId, ssoUrl: conn.samlSsoUrl, certificates: conn.samlCertificates };
  }

  /** The account whose verified domain matches, if its SSO is enabled. */
  async connectionForDomain(domain: string): Promise<SsoConnection | null> {
    const [row] = await this.db
      .select({ conn: ssoConnections })
      .from(ssoDomains)
      .innerJoin(ssoConnections, eq(ssoConnections.accountId, ssoDomains.accountId))
      .where(and(eq(ssoDomains.domain, domain), isNotNull(ssoDomains.verifiedAt)))
      .limit(1);
    return row?.conn ?? null;
  }

  async verifiedDomains(accountId: string): Promise<string[]> {
    const rows = await this.db
      .select({ domain: ssoDomains.domain })
      .from(ssoDomains)
      .where(and(eq(ssoDomains.accountId, accountId), isNotNull(ssoDomains.verifiedAt)));
    return rows.map((r) => r.domain);
  }

  async view(auth: AuthContext): Promise<SsoConfigPayload> {
    this.assertAdmin(auth);
    const conn = await this.connection(auth.accountId);
    const domains = await this.domains(auth.accountId);
    let clientId: string | null = null;
    if (conn?.oidcClientIdEnc) {
      try {
        clientId = this.box.decrypt(conn.oidcClientIdEnc, `oidc-client-id:${conn.accountId}`);
      } catch {
        clientId = null;
      }
    }
    return {
      configured: !!conn,
      protocol: (conn?.protocol as SsoProtocol) ?? null,
      enabled: conn?.enabled ?? false,
      enforce: conn?.enforce ?? false,
      jitProvisioning: conn?.jitProvisioning ?? false,
      defaultRole: conn?.defaultRole ?? 'member',
      oidc: {
        issuer: conn?.oidcIssuer ?? null,
        clientId,
        hasClientSecret: !!conn?.oidcClientSecretEnc,
        scopes: conn?.oidcScopes || DEFAULT_SCOPES,
        redirectUri: this.oidcRedirectUri(),
      },
      saml: {
        metadataUrl: conn?.samlMetadataUrl ?? null,
        idpEntityId: conn?.samlIdpEntityId ?? null,
        ssoUrl: conn?.samlSsoUrl ?? null,
        certificates: (conn?.samlCertificates ?? []).map(describeCert),
        spEntityId: this.spEntityId(auth.accountId),
        acsUrl: this.acsUrl(auth.accountId),
        spMetadataUrl: `${this.spEntityId(auth.accountId)}/metadata`,
      },
      domains,
      updatedAt: conn?.updatedAt.toISOString() ?? null,
    };
  }

  // ---------------------------------------------------------------- write

  async upsert(auth: AuthContext, input: UpsertSsoInput): Promise<SsoConfigPayload> {
    this.assertAdmin(auth);
    const existing = await this.connection(auth.accountId);
    const switching = existing && existing.protocol !== input.protocol;
    const values: Partial<typeof ssoConnections.$inferInsert> = {
      protocol: input.protocol,
      enabled: input.enabled ?? existing?.enabled ?? false,
      enforce: input.enforce ?? existing?.enforce ?? false,
      jitProvisioning: input.jitProvisioning ?? existing?.jitProvisioning ?? false,
      defaultRole: input.defaultRole ?? existing?.defaultRole ?? 'member',
      updatedByUserId: auth.userId,
      updatedAt: new Date(),
    };
    if (values.defaultRole === 'admin') throw new BadRequestException('Provisioned members cannot default to admin');

    if (input.protocol === 'oidc') {
      const issuer = (input.oidcIssuer ?? (switching ? undefined : existing?.oidcIssuer) ?? '').trim().replace(/\/+$/, '');
      if (!issuer) throw new BadRequestException({ code: 'oidc_issuer_required', message: 'The OIDC issuer URL is required.' });
      values.oidcIssuer = issuer;
      if (input.oidcClientId !== undefined) values.oidcClientIdEnc = this.box.encrypt(input.oidcClientId.trim(), `oidc-client-id:${auth.accountId}`);
      if (input.oidcClientSecret !== undefined) {
        values.oidcClientSecretEnc = this.box.encrypt(input.oidcClientSecret, `oidc-client-secret:${auth.accountId}`);
      }
      if (input.oidcScopes !== undefined) {
        const scopes = input.oidcScopes.split(/\s+/).filter(Boolean);
        if (!scopes.includes('openid')) scopes.unshift('openid');
        if (!scopes.includes('email')) scopes.push('email');
        values.oidcScopes = scopes.join(' ');
      }
      if (!(values.oidcClientIdEnc ?? existing?.oidcClientIdEnc) || !(values.oidcClientSecretEnc ?? existing?.oidcClientSecretEnc)) {
        throw new BadRequestException({ code: 'oidc_client_required', message: 'Client ID and client secret are required.' });
      }
      // Validate the issuer now rather than at the first login.
      try {
        await this.oidc.discover(issuer, true);
      } catch (err) {
        throw new BadRequestException({ code: 'oidc_discovery_failed', message: (err as Error).message });
      }
    } else {
      const idp = await this.resolveSamlIdp(input, switching ? null : existing);
      values.samlMetadataUrl = input.samlMetadataUrl ?? (input.samlMetadataXml ? null : existing?.samlMetadataUrl ?? null);
      values.samlIdpEntityId = idp.entityId;
      values.samlSsoUrl = idp.ssoUrl;
      values.samlCertificates = idp.certificates;
    }

    if (values.enforce) {
      if (!values.enabled) throw new BadRequestException({ code: 'sso_not_enabled', message: 'Turn SSO on before enforcing it.' });
      if ((await this.verifiedDomains(auth.accountId)).length === 0) {
        throw new BadRequestException({ code: 'no_verified_domain', message: 'Verify at least one email domain before enforcing SSO.' });
      }
    }

    await this.db
      .insert(ssoConnections)
      .values({ accountId: auth.accountId, ...(values as typeof ssoConnections.$inferInsert) })
      .onConflictDoUpdate({ target: ssoConnections.accountId, set: values });

    await this.audit.record(auth, {
      action: 'sso.config_updated',
      targetType: 'sso_connection',
      targetId: auth.accountId,
      metadata: {
        protocol: input.protocol,
        enabled: values.enabled,
        enforce: values.enforce,
        jitProvisioning: values.jitProvisioning,
        defaultRole: values.defaultRole,
        // Which fields changed — never their (secret) values.
        changed: Object.keys(input).filter((k) => (input as unknown as Record<string, unknown>)[k] !== undefined),
      },
    });
    return this.view(auth);
  }

  async remove(auth: AuthContext): Promise<void> {
    this.assertAdmin(auth);
    const deleted = await this.db.delete(ssoConnections).where(eq(ssoConnections.accountId, auth.accountId)).returning({ id: ssoConnections.accountId });
    if (!deleted.length) throw new NotFoundException('SSO is not configured');
    await this.audit.record(auth, { action: 'sso.config_deleted', targetType: 'sso_connection', targetId: auth.accountId });
  }

  private async resolveSamlIdp(input: UpsertSsoInput, existing: SsoConnection | null): Promise<IdpMetadata> {
    try {
      if (input.samlMetadataXml) return parseIdpMetadata(input.samlMetadataXml);
      if (input.samlMetadataUrl) {
        await assertFetchableUrl(input.samlMetadataUrl, this.strict);
        const res = await fetchLimited(input.samlMetadataUrl, { headers: { accept: 'application/samlmetadata+xml, application/xml' } });
        if (!res.ok) throw new SamlValidationError('metadata_fetch_failed', `Metadata URL answered HTTP ${res.status}`);
        return parseIdpMetadata(res.text);
      }
      const entityId = input.samlIdpEntityId ?? existing?.samlIdpEntityId;
      const ssoUrl = input.samlSsoUrl ?? existing?.samlSsoUrl;
      const certificates = (input.samlCertificates ?? existing?.samlCertificates ?? []).map(toPem);
      if (!entityId || !ssoUrl || certificates.length === 0) {
        throw new SamlValidationError('saml_incomplete', 'Provide IdP metadata (URL or XML), or the entity ID, SSO URL and signing certificate.');
      }
      await assertFetchableUrl(ssoUrl, false); // shape only; the browser, not the server, visits it
      return { entityId, ssoUrl, certificates };
    } catch (err) {
      if (err instanceof SamlValidationError || err instanceof UnsafeUrlError) {
        throw new BadRequestException({ code: (err as SamlValidationError).code ?? 'saml_invalid', message: err.message });
      }
      throw new BadRequestException({ code: 'metadata_fetch_failed', message: (err as Error).message });
    }
  }

  // -------------------------------------------------------------- domains

  async domains(accountId: string): Promise<DomainPayload[]> {
    const rows = await this.db.select().from(ssoDomains).where(eq(ssoDomains.accountId, accountId)).orderBy(asc(ssoDomains.createdAt));
    return rows.map(domainPayload);
  }

  async addDomain(auth: AuthContext, rawDomain: string): Promise<DomainPayload> {
    this.assertAdmin(auth);
    const domain = normalizeDomain(rawDomain);
    if (!domain) throw new BadRequestException({ code: 'invalid_domain', message: 'Enter a domain such as acme.com.' });
    const [taken] = await this.db
      .select({ id: ssoDomains.id })
      .from(ssoDomains)
      .where(and(eq(ssoDomains.domain, domain), isNotNull(ssoDomains.verifiedAt), ne(ssoDomains.accountId, auth.accountId)))
      .limit(1);
    if (taken) throw new ConflictException({ code: 'domain_claimed', message: 'Another account has already verified this domain.' });
    const [row] = await this.db
      .insert(ssoDomains)
      .values({ accountId: auth.accountId, domain, verificationToken: randomToken(24) })
      .onConflictDoNothing()
      .returning();
    if (!row) throw new ConflictException({ code: 'domain_exists', message: 'This domain is already listed.' });
    await this.audit.record(auth, { action: 'sso.domain_added', targetType: 'sso_domain', targetId: row.id, metadata: { domain } });
    return domainPayload(row);
  }

  async verifyDomain(auth: AuthContext, id: string): Promise<DomainPayload> {
    this.assertAdmin(auth);
    const [row] = await this.db
      .select()
      .from(ssoDomains)
      .where(and(eq(ssoDomains.id, id), eq(ssoDomains.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Domain not found');
    if (row.verifiedAt) return domainPayload(row);

    let records: string[][] = [];
    try {
      records = await this.resolver.resolveTxt(txtRecordName(row.domain));
    } catch {
      records = [];
    }
    const now = new Date();
    if (!recordsContainToken(records, row.verificationToken)) {
      await this.db.update(ssoDomains).set({ lastCheckedAt: now }).where(eq(ssoDomains.id, row.id));
      throw new BadRequestException({
        code: 'txt_record_not_found',
        message: `Add a TXT record ${txtRecordName(row.domain)} with value "${txtRecordValue(row.verificationToken)}", then try again. DNS changes can take a while to appear.`,
      });
    }
    try {
      const [updated] = await this.db
        .update(ssoDomains)
        .set({ verifiedAt: now, lastCheckedAt: now })
        .where(eq(ssoDomains.id, row.id))
        .returning();
      await this.audit.record(auth, { action: 'sso.domain_verified', targetType: 'sso_domain', targetId: row.id, metadata: { domain: row.domain } });
      return domainPayload(updated);
    } catch {
      // Partial unique index: someone else verified it first.
      throw new ConflictException({ code: 'domain_claimed', message: 'Another account has already verified this domain.' });
    }
  }

  async removeDomain(auth: AuthContext, id: string): Promise<void> {
    this.assertAdmin(auth);
    const conn = await this.connection(auth.accountId);
    const [row] = await this.db
      .select()
      .from(ssoDomains)
      .where(and(eq(ssoDomains.id, id), eq(ssoDomains.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Domain not found');
    if (conn?.enforce && row.verifiedAt && (await this.verifiedDomains(auth.accountId)).length <= 1) {
      throw new BadRequestException({ code: 'last_verified_domain', message: 'Stop enforcing SSO before removing the last verified domain.' });
    }
    await this.db.delete(ssoDomains).where(eq(ssoDomains.id, id));
    await this.audit.record(auth, { action: 'sso.domain_removed', targetType: 'sso_domain', targetId: id, metadata: { domain: row.domain } });
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can manage single sign-on');
  }
}

function domainPayload(row: typeof ssoDomains.$inferSelect): DomainPayload {
  return {
    id: row.id,
    domain: row.domain,
    verified: !!row.verifiedAt,
    verifiedAt: row.verifiedAt?.toISOString() ?? null,
    lastCheckedAt: row.lastCheckedAt?.toISOString() ?? null,
    txtRecordName: txtRecordName(row.domain),
    txtRecordValue: txtRecordValue(row.verificationToken),
  };
}

function describeCert(pem: string): { subject: string; notAfter: string; fingerprint256: string } {
  try {
    const cert = new X509Certificate(pem);
    return { subject: cert.subject, notAfter: new Date(cert.validTo).toISOString(), fingerprint256: cert.fingerprint256 };
  } catch {
    return { subject: 'unparseable', notAfter: '', fingerprint256: createHash('sha256').update(pem).digest('hex') };
  }
}
