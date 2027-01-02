import { ApprovalsModule } from '../approvals/approvals.module';
import { Module } from '@nestjs/common';
import { BoardsModule } from '../boards/boards.module';
import { ItemsModule } from '../items/items.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { AutomationContextService } from './automation-context.service';
import { AutomationEngine } from './automation-engine.service';
import { AutomationsController } from './automations.controller';
import { AutomationsService } from './automations.service';

/** Board automations ("When X, if Y, then Z") on the event backbone. */
@Module({
  imports: [BoardsModule, ItemsModule, NotificationsModule, ApprovalsModule],
  controllers: [AutomationsController],
  providers: [AutomationContextService, AutomationEngine, AutomationsService],
  exports: [AutomationEngine],
})
export class AutomationsModule {}
