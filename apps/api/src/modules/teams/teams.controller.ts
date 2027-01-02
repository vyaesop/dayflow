import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Patch, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  MinLength,
  ValidateIf,
} from 'class-validator';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { TEAM_COLORS, TeamsService } from './teams.service';

const TEAM_ROLES = ['owner', 'member'] as const;

export class CreateTeamDto {
  @ApiProperty({ example: 'Design' })
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;

  @ApiPropertyOptional({ enum: TEAM_COLORS, default: 'blue' })
  @IsOptional()
  @IsIn(TEAM_COLORS)
  color?: string;

  @ApiPropertyOptional({ nullable: true, description: '/v1/files/<id>/content of an uploaded image, or an https URL' })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(2048)
  avatarUrl?: string | null;

  @ApiPropertyOptional({ type: [String], description: 'Initial members (active account members)' })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  memberIds?: string[];
}

export class UpdateTeamDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name?: string;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(500)
  description?: string | null;

  @ApiPropertyOptional({ enum: TEAM_COLORS })
  @IsOptional()
  @IsIn(TEAM_COLORS)
  color?: string;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(2048)
  avatarUrl?: string | null;
}

export class AddTeamMembersDto {
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(500)
  @IsUUID('all', { each: true })
  userIds!: string[];

  @ApiPropertyOptional({ enum: TEAM_ROLES, default: 'member' })
  @IsOptional()
  @IsIn(TEAM_ROLES)
  role?: (typeof TEAM_ROLES)[number];
}

export class ChangeTeamMemberRoleDto {
  @ApiProperty({ enum: TEAM_ROLES })
  @IsIn(TEAM_ROLES)
  role!: (typeof TEAM_ROLES)[number];
}

@ApiTags('teams')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'account:read', write: 'teams:write' })
@Controller('teams')
export class TeamsController {
  constructor(private readonly teams: TeamsService) {}

  @Get()
  @ApiOperation({ summary: 'Teams of the account (guests: only their own), with member counts and your role' })
  list(@CurrentAuth() auth: AuthContext) {
    return this.teams.list(auth);
  }

  @Post()
  @ApiOperation({ summary: 'Create a team (account admins)' })
  create(@CurrentAuth() auth: AuthContext, @Body() dto: CreateTeamDto) {
    return this.teams.create(auth, dto);
  }

  @Get(':id')
  @ApiOperation({ summary: 'A team with its members' })
  get(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.teams.get(auth, id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Rename a team or change its description, color or avatar (team owners and admins)' })
  update(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateTeamDto) {
    return this.teams.update(auth, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Delete a team (account admins); its board memberships go with it' })
  remove(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string) {
    return this.teams.remove(auth, id);
  }

  @Post(':id/members')
  @ApiOperation({ summary: 'Add people to a team, or set their team role (team owners and admins)' })
  addMembers(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) id: string, @Body() dto: AddTeamMembersDto) {
    return this.teams.addMembers(auth, id, dto.userIds, dto.role ?? 'member');
  }

  @Patch(':id/members/:userId')
  @ApiOperation({ summary: "Change someone's team role (team owners and admins)" })
  changeMemberRole(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('userId', ParseUUIDPipe) userId: string,
    @Body() dto: ChangeTeamMemberRoleDto,
  ) {
    return this.teams.changeMemberRole(auth, id, userId, dto.role);
  }

  @Delete(':id/members/:userId')
  @ApiOperation({ summary: 'Remove someone from a team (team owners and admins; anyone may leave)' })
  removeMember(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('userId', ParseUUIDPipe) userId: string,
  ) {
    return this.teams.removeMember(auth, id, userId);
  }
}
