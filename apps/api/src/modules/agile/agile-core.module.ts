import { Module } from '@nestjs/common';
import { AgileHooksService } from './agile-hooks.service';
import { WorkflowService } from './workflow.service';

/**
 * The parts of the agile features the boards write paths depend on
 * (workflow enforcement, status history, item-type and sprint checks). Kept
 * apart from `AgileModule` — which itself depends on the boards module for
 * its writes — so there is no import cycle.
 */
@Module({
  providers: [WorkflowService, AgileHooksService],
  exports: [WorkflowService, AgileHooksService],
})
export class AgileCoreModule {}
