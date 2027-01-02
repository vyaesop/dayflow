import { Module } from '@nestjs/common';
import { BoardsModule } from '../boards/boards.module';
import { AgileCoreModule } from './agile-core.module';
import { AgileController } from './agile.controller';
import { AgileService } from './agile.service';
import { ReleasesService } from './releases.service';
import { ReportsService } from './reports.service';
import { SprintsService } from './sprints.service';

/**
 * Jira-style agile features: workflows, item types, sprints & backlog,
 * releases, status history and reports. The write-path hooks live in
 * `AgileCoreModule` (imported by the boards module); this module adds the
 * endpoints, which write through the boards services.
 */
@Module({
  imports: [BoardsModule, AgileCoreModule],
  controllers: [AgileController],
  providers: [AgileService, SprintsService, ReleasesService, ReportsService],
  exports: [AgileCoreModule, ReportsService],
})
export class AgileModule {}
