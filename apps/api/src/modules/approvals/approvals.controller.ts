import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { ArrayMaxSize, IsArray, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import { ApiTokenScope } from '../../common/api-scopes';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { ApprovalsService } from './approvals.service';

export class ApprovalCommentDto {
  @ApiPropertyOptional({ description: 'Shown with the decision; required to reject when the column says so' })
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  comment?: string;
}

export class ReassignApprovalDto {
  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(50)
  @IsUUID('all', { each: true })
  userIds?: string[];

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(20)
  @IsUUID('all', { each: true })
  teamIds?: string[];
}

/** Approval column actions (docs/api/approvals.md). The cell itself is never written directly. */
@ApiTags('approvals')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller('items/:itemId/approvals/:columnId')
export class ApprovalsController {
  constructor(private readonly approvals: ApprovalsService) {}

  @Get()
  @ApiOperation({ summary: 'The approval (state, steps, decisions, rounds) and what the caller may do' })
  get(@CurrentAuth() auth: AuthContext, @Param('itemId', ParseUUIDPipe) itemId: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.approvals.get(auth, itemId, columnId);
  }

  @Post('submit')
  @HttpCode(200)
  @ApiOperation({ summary: 'Submit the item for approval (starts round 1 at step 1)' })
  submit(@CurrentAuth() auth: AuthContext, @Param('itemId', ParseUUIDPipe) itemId: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.approvals.act(auth, itemId, columnId, 'submit');
  }

  @Post('resubmit')
  @HttpCode(200)
  @ApiOperation({ summary: 'Resubmit a rejected request (a new round from step 1)' })
  resubmit(@CurrentAuth() auth: AuthContext, @Param('itemId', ParseUUIDPipe) itemId: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.approvals.act(auth, itemId, columnId, 'resubmit');
  }

  @Post('approve')
  @HttpCode(200)
  @ApiOperation({ summary: 'Approve the current step (awaited approvers only)' })
  approve(
    @CurrentAuth() auth: AuthContext,
    @Param('itemId', ParseUUIDPipe) itemId: string,
    @Param('columnId', ParseUUIDPipe) columnId: string,
    @Body() dto: ApprovalCommentDto,
  ) {
    return this.approvals.act(auth, itemId, columnId, 'approve', { comment: dto.comment });
  }

  @Post('reject')
  @HttpCode(200)
  @ApiOperation({ summary: 'Reject the request (awaited approvers only)' })
  reject(
    @CurrentAuth() auth: AuthContext,
    @Param('itemId', ParseUUIDPipe) itemId: string,
    @Param('columnId', ParseUUIDPipe) columnId: string,
    @Body() dto: ApprovalCommentDto,
  ) {
    return this.approvals.act(auth, itemId, columnId, 'reject', { comment: dto.comment });
  }

  @Post('withdraw')
  @HttpCode(200)
  @ApiOperation({ summary: 'Withdraw a pending request (submitter or board owner)' })
  withdraw(@CurrentAuth() auth: AuthContext, @Param('itemId', ParseUUIDPipe) itemId: string, @Param('columnId', ParseUUIDPipe) columnId: string) {
    return this.approvals.act(auth, itemId, columnId, 'withdraw');
  }

  @Post('reassign')
  @HttpCode(200)
  @ApiOperation({ summary: "Replace the current step's awaited approvers (board owners)" })
  reassign(
    @CurrentAuth() auth: AuthContext,
    @Param('itemId', ParseUUIDPipe) itemId: string,
    @Param('columnId', ParseUUIDPipe) columnId: string,
    @Body() dto: ReassignApprovalDto,
  ) {
    return this.approvals.act(auth, itemId, columnId, 'reassign', { userIds: dto.userIds, teamIds: dto.teamIds });
  }
}
