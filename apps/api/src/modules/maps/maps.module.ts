import { Module } from '@nestjs/common';
import { BoardsModule } from '../boards/boards.module';
import { ViewsModule } from '../views/views.module';
import { MapsController } from './maps.controller';
import { MapsService } from './maps.service';

/** Geography: GeoJSON import/export (the column type and map view config live in columns/ and views/). */
@Module({
  imports: [BoardsModule, ViewsModule],
  controllers: [MapsController],
  providers: [MapsService],
})
export class MapsModule {}
