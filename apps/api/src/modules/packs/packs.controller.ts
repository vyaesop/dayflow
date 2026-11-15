import { BadRequestException, Body, Controller, Get, NotFoundException, Param, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiBody, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { z } from 'zod';
import { ApiTokenScope } from '../../common/api-scopes';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { builtInPacks, findBuiltInPack, packSummary } from './pack-catalog';
import { PackExporterService } from './pack-exporter.service';
import { PackInstallerService } from './pack-installer.service';
import { validatePack } from './pack-schema';

const installBody = z
  .object({
    packId: z.string().max(80).optional(),
    pack: z.unknown().optional(),
    dryRun: z.boolean().optional(),
    targetWorkspaceId: z.string().uuid().optional(),
    onConflict: z.enum(['fail', 'rename']).optional(),
    includeSampleItems: z.boolean().optional(),
    applySettings: z.boolean().optional(),
  })
  .strict();

const exportBody = z
  .object({
    workspaceIds: z.array(z.string().uuid()).max(50).optional(),
    boardIds: z.array(z.string().uuid()).max(200).optional(),
    includeItems: z.boolean().optional(),
    includeSettings: z.boolean().optional(),
    manifest: z
      .object({
        id: z.string().max(80).optional(),
        name: z.string().max(120).optional(),
        version: z.string().max(40).optional(),
        description: z.string().max(2000).optional(),
        author: z.string().max(200).optional(),
        locales: z.array(z.string().max(10)).max(20).optional(),
      })
      .strict()
      .optional(),
  })
  .strict();

function parse<T>(schema: z.ZodType<T>, body: unknown): T {
  const parsed = schema.safeParse(body ?? {});
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    throw new BadRequestException({ code: 'invalid_request', message: `${issue.path.join('.') || 'body'}: ${issue.message}`, path: issue.path.join('.') });
  }
  return parsed.data;
}

/** Solution packs: a gallery of built-in packs, install/upgrade (admins), export (admins). See docs/api/solution-packs.md. */
@ApiTags('solution packs')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('packs')
export class PacksController {
  constructor(
    private readonly installer: PackInstallerService,
    private readonly exporter: PackExporterService,
  ) {}

  @Get()
  @ApiTokenScope('account:read')
  @ApiOperation({ summary: 'Gallery of the built-in solution packs (manifest and contents summary)' })
  gallery() {
    return builtInPacks().map(packSummary);
  }

  @Get('installed')
  @ApiTokenScope('admin')
  @ApiOperation({ summary: 'Packs installed in this organisation, with available upgrades (admins only)' })
  installed(@CurrentAuth() auth: AuthContext) {
    return this.installer.listInstalled(auth);
  }

  @Get(':packId')
  @ApiTokenScope('account:read')
  @ApiOperation({ summary: 'A built-in pack document (to preview, download or edit and install)' })
  get(@Param('packId') packId: string) {
    const pack = findBuiltInPack(packId);
    if (!pack) throw new NotFoundException({ code: 'pack_not_found', message: `No built-in pack "${packId}"` });
    return pack;
  }

  @Post('validate')
  @ApiTokenScope('account:read')
  @ApiBody({ schema: { type: 'object', description: 'A pack document' } })
  @ApiOperation({ summary: 'Validates a pack document against the format (no database access)' })
  validate(@Body() body: unknown) {
    const result = validatePack(body);
    return result.ok ? { ok: true, summary: packSummary(result.pack) } : result;
  }

  @Post('install')
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiTokenScope('admin')
  @ApiBody({ schema: { type: 'object', description: '{ packId | pack, dryRun?, targetWorkspaceId?, onConflict?, includeSampleItems?, applySettings? }' } })
  @ApiOperation({ summary: 'Installs (or upgrades) a pack in one transaction; dryRun rehearses it and rolls back (admins only)' })
  install(@CurrentAuth() auth: AuthContext, @Body() body: unknown) {
    return this.installer.install(auth, parse(installBody, body));
  }

  @Post('preview')
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiTokenScope('admin')
  @ApiBody({ schema: { type: 'object', description: 'Same body as /packs/install; always a dry run' } })
  @ApiOperation({ summary: 'Dry-run preview: what an install would create, conflicts, missing feature flags (admins only)' })
  preview(@CurrentAuth() auth: AuthContext, @Body() body: unknown) {
    return this.installer.install(auth, { ...parse(installBody, body), dryRun: true });
  }

  @Post('export')
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiTokenScope('admin')
  @ApiBody({ schema: { type: 'object', description: '{ workspaceIds?, boardIds?, includeItems?, includeSettings?, manifest? }' } })
  @ApiOperation({ summary: 'Builds a pack from workspaces/boards, ids replaced by keys (admins only)' })
  export(@CurrentAuth() auth: AuthContext, @Body() body: unknown) {
    return this.exporter.export(auth, parse(exportBody, body));
  }
}
