import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { RequiresFeature } from '../../settings/feature.guard';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiQuery, ApiTags } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsOptional,
  IsString,
  IsUrl,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { ApiTokenScope } from '../../../common/api-scopes';
import type { AuthContext } from '../../../common/auth-context';
import { CurrentAuth } from '../../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../../common/jwt-auth.guard';
import { WEBHOOK_EVENT_TYPES } from './webhook-events';
import { WebhooksService } from './webhooks.service';

const URL_OPTIONS = { require_tld: false, require_protocol: true, protocols: ['http', 'https'] };

export class CreateWebhookDto {
  @ApiProperty({ example: 'https://example.com/dayflow/webhook' })
  @IsUrl(URL_OPTIONS)
  @MaxLength(2048)
  url!: string;

  @ApiProperty({ isArray: true, example: ['item.created', 'status.changed'], description: `Any of: *, ${WEBHOOK_EVENT_TYPES.join(', ')}` })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(50)
  @IsString({ each: true })
  events!: string[];

  @ApiPropertyOptional({ description: 'Board-scoped webhook; omit for account-wide (admins only)' })
  @IsOptional()
  @IsUUID()
  boardId?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  description?: string;
}

export class UpdateWebhookDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl(URL_OPTIONS)
  @MaxLength(2048)
  url?: string;

  @ApiPropertyOptional({ isArray: true })
  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(50)
  @IsString({ each: true })
  events?: string[];

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  description?: string;

  @ApiPropertyOptional({ description: 'false pauses deliveries; true re-enables (and resets the failure counter)' })
  @IsOptional()
  @IsBoolean()
  enabled?: boolean;
}

@ApiTags('webhooks')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope('webhooks:write')
@RequiresFeature('webhooks')
@Controller('webhooks')
export class WebhooksController {
  constructor(private readonly webhooks: WebhooksService) {}

  @Get('event-types')
  @ApiOperation({ summary: 'Event types a webhook can subscribe to' })
  eventTypes() {
    return WEBHOOK_EVENT_TYPES;
  }

  @Get()
  @ApiOperation({ summary: 'Webhooks you created (admins: every webhook in the account)' })
  @ApiQuery({ name: 'boardId', required: false })
  list(@CurrentAuth() auth: AuthContext, @Query('boardId', new ParseUUIDPipe({ optional: true })) boardId?: string) {
    return this.webhooks.list(auth, { boardId });
  }

  @Post()
  @ApiOperation({
    summary: 'Create a webhook. Runs the URL challenge first; the signing `secret` is returned once.',
    description:
      'The endpoint receives POST {"challenge":"…","type":"webhook.challenge"} and must answer 2xx with {"challenge":"<same value>"}.',
  })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateWebhookDto) {
    return this.webhooks.create(auth, dto);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One webhook' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.webhooks.get(auth, id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Change URL (re-challenged), events, description, or enable/disable' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateWebhookDto) {
    return this.webhooks.update(auth, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Delete a webhook and its delivery log' })
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.webhooks.remove(auth, id);
  }

  @Post(':id/rotate-secret')
  @HttpCode(200)
  @ApiOperation({ summary: 'Replace the signing secret; the new one is returned once' })
  rotate(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.webhooks.rotateSecret(auth, id);
  }

  @Post(':id/test')
  @HttpCode(200)
  @ApiOperation({ summary: 'Send a signed `webhook.test` event now and return the logged delivery' })
  test(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.webhooks.sendTest(auth, id);
  }

  @Get(':id/deliveries')
  @ApiOperation({ summary: 'Delivery log, newest first (status, attempts, status code, latency, truncated response)' })
  @ApiQuery({ name: 'limit', required: false })
  @ApiQuery({ name: 'before', required: false, description: 'Delivery id to page from' })
  @ApiQuery({ name: 'status', required: false, enum: ['pending', 'succeeded', 'failed', 'skipped'] })
  deliveries(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Query('limit') limit?: string,
    @Query('before', new ParseUUIDPipe({ optional: true })) before?: string,
    @Query('status') status?: string,
  ) {
    return this.webhooks.deliveries(auth, id, { limit: limit ? Number(limit) : undefined, before, status });
  }

  @Get(':id/deliveries/:deliveryId')
  @ApiOperation({ summary: 'One delivery including the exact body that was sent' })
  delivery(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('deliveryId', ParseUUIDPipe) deliveryId: string,
  ) {
    return this.webhooks.delivery(auth, id, deliveryId);
  }

  @Post(':id/deliveries/:deliveryId/redeliver')
  @ApiOperation({ summary: 'Queue the same body again (freshly signed) as a new delivery' })
  redeliver(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('deliveryId', ParseUUIDPipe) deliveryId: string,
  ) {
    return this.webhooks.redeliver(auth, id, deliveryId);
  }
}
