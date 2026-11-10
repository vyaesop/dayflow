import { Module } from '@nestjs/common';
import { BoardsModule } from '../boards/boards.module';
import { ViewsModule } from '../views/views.module';
import { BoardItemsService } from './board-items.service';
import { ItemQueryService } from './item-query.service';
import { QueryCapabilitiesService } from './query-capabilities.service';
import { QueryController } from './query.controller';

/**
 * The scalable read side: paged board items through compiled view filters,
 * and the cross-board item query behind My Work and dashboards.
 */
@Module({
  imports: [BoardsModule, ViewsModule],
  controllers: [QueryController],
  providers: [QueryCapabilitiesService, BoardItemsService, ItemQueryService],
  exports: [ItemQueryService, QueryCapabilitiesService],
})
export class QueryModule {}
