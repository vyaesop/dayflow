import { Global, Module } from '@nestjs/common';
import { FilesModule } from '../files/files.module';
import { FeatureGuard } from './feature.guard';
import { PublicBrandingController, SettingsController } from './settings.controller';
import { SettingsService } from './settings.service';

/**
 * Organisation settings (branding, terminology, locale defaults, feature
 * flags). Global so any module can read flags, the org time zone or email
 * branding, and so `@RequiresFeature()` resolves its guard anywhere.
 */
@Global()
@Module({
  imports: [FilesModule],
  controllers: [SettingsController, PublicBrandingController],
  providers: [SettingsService, FeatureGuard],
  exports: [SettingsService, FeatureGuard],
})
export class SettingsModule {}
