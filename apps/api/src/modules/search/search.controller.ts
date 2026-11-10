import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { FullSearchQueryDto } from '../query/dto/query.dto';
import { SearchService } from './search.service';

@ApiTags('search')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class SearchController {
  constructor(private readonly search: SearchService) {}

  @Get('search')
  @ApiOperation({ summary: 'Search boards and items by name (min 2 characters)' })
  @ApiQuery({ name: 'q', required: true, example: 'launch' })
  run(@CurrentAuth() auth: AuthContext, @Query('q') q = '') {
    return this.search.search(auth, q);
  }

  @Get('search/full')
  @ApiOperation({
    summary:
      'Full-text search: boards, items (names and text cells), updates, files and people, ranked, with highlights',
  })
  full(@CurrentAuth() auth: AuthContext, @Query() dto: FullSearchQueryDto) {
    return this.search.fullSearch(auth, dto);
  }
}
