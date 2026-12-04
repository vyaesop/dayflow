import { Module } from '@nestjs/common';
import { BoardsModule } from '../boards/boards.module';
import { FilesModule } from '../files/files.module';
import { FormsController, PublicFormsController } from './forms.controller';
import { FormsService } from './forms.service';

/** Public forms (docs/api/forms.md). */
@Module({
  imports: [BoardsModule, FilesModule],
  controllers: [FormsController, PublicFormsController],
  providers: [FormsService],
})
export class FormsModule {}
