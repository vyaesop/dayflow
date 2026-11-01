import { Module } from '@nestjs/common';
import { MaintenanceService } from './maintenance.service';

/**
 * Housekeeping as recurring jobs on the Postgres queue (see
 * MaintenanceService), so it runs on long-running and serverless hosts alike.
 */
@Module({ providers: [MaintenanceService] })
export class MaintenanceModule {}
