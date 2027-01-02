import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiTags } from '@nestjs/swagger';
import { IsIn, IsString, MaxLength, MinLength } from 'class-validator';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { NotificationsService } from './notifications.service';
import { PushService } from './push.service';

const PLATFORMS = ['android', 'ios', 'web'] as const;

export class DeviceTokenDto {
  @ApiProperty({ description: 'Firebase installation id of the device' })
  @IsString()
  @MinLength(1)
  @MaxLength(4096)
  token!: string;
}

export class RegisterDeviceDto extends DeviceTokenDto {
  @ApiProperty({ enum: PLATFORMS })
  @IsIn(PLATFORMS)
  platform!: (typeof PLATFORMS)[number];
}

@ApiTags('notifications')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('notifications')
export class NotificationsController {
  constructor(
    private readonly notifications: NotificationsService,
    private readonly push: PushService,
  ) {}

  @Get()
  @ApiOperation({ summary: 'Notification feed for the current user and account' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.notifications.list(auth);
  }

  @Post('read-all')
  @ApiOperation({ summary: 'Mark every unread notification as read' })
  markAllRead(@CurrentAuth() auth: AuthContext) {
    return this.notifications.markAllRead(auth);
  }

  @Get('push')
  @ApiOperation({ summary: 'Whether this server can send push notifications' })
  pushStatus() {
    return { enabled: this.push.enabled };
  }

  @Post('devices')
  @HttpCode(200)
  @ApiOperation({ summary: 'Register this device for push; it moves to the caller if someone else used it before' })
  async registerDevice(@CurrentAuth() auth: AuthContext, @Body() dto: RegisterDeviceDto) {
    await this.push.register(auth.userId, dto.token, dto.platform);
    return { ok: true };
  }

  @Post('devices/remove')
  @HttpCode(200)
  @ApiOperation({ summary: 'Stop push to this device (on sign-out)' })
  async removeDevice(@CurrentAuth() auth: AuthContext, @Body() dto: DeviceTokenDto) {
    await this.push.unregister(auth.userId, dto.token);
    return { ok: true };
  }

  @Post(':id/read')
  @ApiOperation({ summary: 'Mark one notification as read' })
  markRead(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.notifications.markRead(auth, id);
  }
}
