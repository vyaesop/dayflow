import { Body, Controller, Headers, HttpCode, Post, Req, UseGuards } from '@nestjs/common';
import { RlsBypass } from '../../db/rls-bypass';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import type { Request } from 'express';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { normalizeIp } from '../security/cidr';
import { AuthService, type ClientMeta } from './auth.service';
import {
  ChangePasswordDto,
  CompleteSignupDto,
  GoogleLoginDto,
  MfaChallengeDto,
  MfaLoginDto,
  PasswordLoginDto,
  RefreshDto,
  RequestOtpDto,
  SelectAccountDto,
  SwitchAccountDto,
  VerifyOtpDto,
} from './dto/auth.dto';

function clientOf(req: Request): ClientMeta {
  const ua = req.headers['user-agent'];
  return { ip: normalizeIp(req.ip ?? req.socket?.remoteAddress), userAgent: typeof ua === 'string' ? ua : undefined };
}

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('otp/request')
  @RlsBypass('auth.otp')
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOperation({ summary: 'Send a 6-digit verification code to an email address' })
  requestOtp(@Body() dto: RequestOtpDto) {
    return this.auth.requestOtp(dto.email, dto.purpose);
  }

  @Post('otp/verify')
  @RlsBypass('auth.otp')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Verify an OTP code; returns a signup token or the account picker payload' })
  verifyOtp(@Body() dto: VerifyOtpDto, @Req() req: Request) {
    return this.auth.verifyOtp(dto.email, dto.code, clientOf(req));
  }

  @Post('signup/complete')
  @RlsBypass('auth.signup')
  @HttpCode(201)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Create the user + account after OTP verification and the onboarding wizard' })
  completeSignup(@Body() dto: CompleteSignupDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.completeSignup(dto, userAgent, clientOf(req));
  }

  @Post('login/select')
  @RlsBypass('auth.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOperation({ summary: 'Choose an account to log in (after OTP verify for an existing user)' })
  selectAccount(@Body() dto: SelectAccountDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.selectAccount(dto.selectToken, dto.accountId, userAgent, clientOf(req));
  }

  @Post('login/password')
  @RlsBypass('auth.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Log in with email + password; may answer 2fa_required with a challenge token' })
  passwordLogin(@Body() dto: PasswordLoginDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.passwordLogin(dto.email, dto.password, userAgent, clientOf(req));
  }

  @Post('login/2fa')
  @RlsBypass('auth.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Second login step: TOTP or recovery code for a 2fa challenge (or the first code of a required setup)' })
  secondFactor(@Body() dto: MfaLoginDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.completeSecondFactor(dto.challengeToken, dto.code, userAgent, clientOf(req));
  }

  @Post('login/2fa/setup')
  @RlsBypass('auth.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'When an account requires 2FA and the user has none: start setup with the challenge token' })
  secondFactorSetup(@Body() dto: MfaChallengeDto) {
    return this.auth.startLoginEnrollment(dto.challengeToken);
  }

  @Post('google')
  @RlsBypass('auth.login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOperation({ summary: 'Log in / sign up with a Google ID token' })
  googleLogin(@Body() dto: GoogleLoginDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.googleLogin(dto.idToken, userAgent, clientOf(req));
  }

  @Post('refresh')
  @RlsBypass('auth.refresh')
  @HttpCode(200)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOperation({ summary: 'Rotate the refresh token and mint a new access token' })
  refresh(@Body() dto: RefreshDto, @Req() req: Request, @Headers('user-agent') userAgent?: string) {
    return this.auth.refresh(dto.refreshToken, userAgent, clientOf(req));
  }

  @Post('logout')
  @RlsBypass('auth.logout')
  @HttpCode(204)
  @ApiOperation({ summary: 'Sign out: revokes the refresh token and its session' })
  async logout(@Body() dto: RefreshDto, @Req() req: Request): Promise<void> {
    await this.auth.logout(dto.refreshToken, clientOf(req));
  }

  @Post('switch')
  @RlsBypass('auth.switch-account')
  @HttpCode(200)
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Switch to another account the user belongs to' })
  switchAccount(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SwitchAccountDto,
    @Headers('user-agent') userAgent?: string,
  ) {
    return this.auth.switchAccount(auth, dto.accountId, userAgent);
  }

  @Post('password/change')
  @HttpCode(204)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Change password (signs out every other session; password policy applies)' })
  async changePassword(@CurrentAuth() auth: AuthContext, @Body() dto: ChangePasswordDto): Promise<void> {
    await this.auth.changePassword(auth, dto.currentPassword, dto.newPassword);
  }
}
