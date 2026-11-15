import { Logger, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Env } from '../../config/env';
import { FileVersionsController } from './file-versions.controller';
import { FileVersionsService } from './file-versions.service';
import { FilesController } from './files.controller';
import { FilesService } from './files.service';
import { createStorageDriver } from './storage/storage.factory';
import { STORAGE_DRIVER, type StorageDriver } from './storage/storage-driver';

@Module({
  controllers: [FilesController, FileVersionsController],
  providers: [
    {
      provide: STORAGE_DRIVER,
      inject: [ConfigService],
      useFactory: (config: ConfigService<Env, true>): StorageDriver => {
        const driver = createStorageDriver({
          STORAGE_DRIVER: config.get('STORAGE_DRIVER', { infer: true }),
          UPLOAD_DIR: config.get('UPLOAD_DIR', { infer: true }),
          S3_BUCKET: config.get('S3_BUCKET', { infer: true }),
          S3_REGION: config.get('S3_REGION', { infer: true }),
          S3_ENDPOINT: config.get('S3_ENDPOINT', { infer: true }),
          S3_ACCESS_KEY_ID: config.get('S3_ACCESS_KEY_ID', { infer: true }),
          S3_SECRET_ACCESS_KEY: config.get('S3_SECRET_ACCESS_KEY', { infer: true }),
          S3_FORCE_PATH_STYLE: config.get('S3_FORCE_PATH_STYLE', { infer: true }),
          S3_KEY_PREFIX: config.get('S3_KEY_PREFIX', { infer: true }),
          S3_PRESIGN_TTL_SEC: config.get('S3_PRESIGN_TTL_SEC', { infer: true }),
        });
        new Logger('Files').log(`Storage driver: ${driver.kind}`);
        return driver;
      },
    },
    FilesService,
    FileVersionsService,
  ],
  exports: [FilesService, FileVersionsService, STORAGE_DRIVER],
})
export class FilesModule {}
