import { Global, Module } from '@nestjs/common';
import { BillingController } from './billing.controller';
import { BillingService } from './billing.service';
import { PlanLimitsService } from './plan-limits.service';

/** Global so every module that adds members or boards can check the plan. */
@Global()
@Module({
  controllers: [BillingController],
  providers: [BillingService, PlanLimitsService],
  exports: [PlanLimitsService],
})
export class BillingModule {}
