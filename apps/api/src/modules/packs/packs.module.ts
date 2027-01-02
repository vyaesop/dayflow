import { Module } from '@nestjs/common';
import { AutomationsModule } from '../automations/automations.module';
import { PackExporterService } from './pack-exporter.service';
import { PackInstallerService } from './pack-installer.service';
import { PacksController } from './packs.controller';

/** Solution packs (docs/api/solution-packs.md). */
@Module({
  imports: [AutomationsModule],
  controllers: [PacksController],
  providers: [PackInstallerService, PackExporterService],
})
export class PacksModule {}
