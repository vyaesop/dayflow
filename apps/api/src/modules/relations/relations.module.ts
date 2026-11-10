import { Global, Module } from '@nestjs/common';
import { DependenciesService } from './dependencies.service';
import { LinksService } from './links.service';
import { RelationSettingsService } from './relation-settings.service';
import { RelationsController } from './relations.controller';
import { RelationsService } from './relations.service';
import { TimeTrackingService } from './time-tracking.service';

/**
 * Item links, the link-backed columns (Dependency, Connect boards) and the
 * computed ones (Mirror, Formula, Progress, Time tracking). Global so the
 * boards and items modules can merge computed values into their payloads
 * and route link-cell writes here without import cycles.
 */
@Global()
@Module({
  controllers: [RelationsController],
  providers: [RelationsService, LinksService, DependenciesService, TimeTrackingService, RelationSettingsService],
  exports: [RelationsService, LinksService, DependenciesService, TimeTrackingService, RelationSettingsService],
})
export class RelationsModule {}
