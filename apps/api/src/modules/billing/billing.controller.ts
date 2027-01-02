import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiTags } from '@nestjs/swagger';
import { IsIn, IsInt, Max, Min } from 'class-validator';
import type { AuthContext } from '../../common/auth-context';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import { BillingService } from './billing.service';
import { MAX_SEATS, type Interval } from './plans';

export class SeatsDto {
  @ApiProperty({ minimum: 1, maximum: MAX_SEATS })
  @IsInt()
  @Min(1)
  @Max(MAX_SEATS)
  seats!: number;
}

export class CheckoutDto extends SeatsDto {
  @ApiProperty({ enum: ['month', 'year'] })
  @IsIn(['month', 'year'])
  interval!: Interval;
}

/** Account admins only. API tokens have no billing scope. */
@ApiTags('billing')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('billing')
export class BillingController {
  constructor(private readonly billing: BillingService) {}

  @Get()
  @ApiOperation({ summary: 'Plan, usage, prices and invoices ({mode: off} when billing is not enabled)' })
  overview(@CurrentAuth() auth: AuthContext) {
    return this.billing.overview(auth);
  }

  @Post('trial')
  @HttpCode(200)
  @ApiOperation({ summary: 'Start the one-time Pro trial' })
  startTrial(@CurrentAuth() auth: AuthContext) {
    return this.billing.startTrial(auth);
  }

  @Post('checkout')
  @ApiOperation({ summary: 'Create the invoice for a month or year of Pro' })
  checkout(@CurrentAuth() auth: AuthContext, @Body() dto: CheckoutDto) {
    return this.billing.checkout(auth, dto);
  }

  @Post('seats')
  @ApiOperation({ summary: 'Create the prorated invoice for more seats; `seats` is the new total' })
  addSeats(@CurrentAuth() auth: AuthContext, @Body() dto: SeatsDto) {
    return this.billing.addSeats(auth, dto.seats);
  }

  @Post('invoices/:id/pay-demo')
  @HttpCode(200)
  @ApiOperation({ summary: 'Demo mode: mark an invoice paid without taking money' })
  payDemo(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.billing.payDemo(auth, id);
  }
}
