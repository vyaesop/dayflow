import { ApprovalsModule } from '../approvals/approvals.module';
import { Module } from '@nestjs/common';
import { ActivityModule } from '../activity/activity.module';
import { FilesModule } from '../files/files.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { QueryModule } from '../query/query.module';
import { ItemsController } from './items.controller';
import { ItemsService } from './items.service';

@Module({
  imports: [NotificationsModule, ActivityModule, FilesModule, QueryModule, ApprovalsModule],
  controllers: [ItemsController],
  providers: [ItemsService],
  exports: [ItemsService],
})
export class ItemsModule {}
