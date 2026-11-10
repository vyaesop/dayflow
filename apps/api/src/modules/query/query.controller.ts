import { Body, Controller, Get, HttpCode, Param, ParseIntPipe, ParseUUIDPipe, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentAuth } from '../../common/current-auth.decorator';
import { ApiTokenScope } from '../../common/api-scopes';
import { JwtAuthGuard } from '../../common/jwt-auth.guard';
import type { AuthContext } from '../../common/auth-context';
import { BoardItemsService } from './board-items.service';
import { BoardItemsQueryDto, CrossBoardQueryDto, parseJsonParam } from './dto/query.dto';
import { ItemQueryService } from './item-query.service';

@ApiTags('query')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@ApiTokenScope({ read: 'boards:read', write: 'boards:write' })
@Controller()
export class QueryController {
  constructor(
    private readonly boardItems: BoardItemsService,
    private readonly itemQuery: ItemQueryService,
  ) {}

  @Get('boards/:id/items')
  @ApiOperation({
    summary: 'Page a board\'s items through a view\'s (or inline) filters and sort, with per-group totals',
  })
  @ApiQuery({ name: 'viewId', required: false })
  @ApiQuery({ name: 'filters', required: false, description: 'JSON {conjunction, rules}' })
  @ApiQuery({ name: 'sort', required: false, description: 'JSON [{field, direction}]' })
  @ApiQuery({ name: 'groupId', required: false })
  @ApiQuery({ name: 'limit', required: false, description: '1..500, default 100' })
  @ApiQuery({ name: 'cursor', required: false })
  pageItems(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) boardId: string,
    @Query('viewId', new ParseUUIDPipe({ optional: true })) viewId?: string,
    @Query('filters') filters?: string,
    @Query('sort') sort?: string,
    @Query('groupId', new ParseUUIDPipe({ optional: true })) groupId?: string,
    @Query('limit', new ParseIntPipe({ optional: true })) limit?: number,
    @Query('cursor') cursor?: string,
  ) {
    return this.boardItems.page(auth, boardId, {
      viewId,
      filters: parseJsonParam(filters, 'filters'),
      sort: parseJsonParam(sort, 'sort'),
      groupId,
      limit,
      cursor,
    });
  }

  @Post('boards/:id/items/query')
  @HttpCode(200)
  @ApiOperation({ summary: 'Same as GET /boards/:id/items with the query in the body (no URL length limit)' })
  queryItems(@CurrentAuth() auth: AuthContext, @Param('id', ParseUUIDPipe) boardId: string, @Body() dto: BoardItemsQueryDto) {
    return this.boardItems.page(auth, boardId, dto);
  }

  @Post('items/query')
  @HttpCode(200)
  @ApiOperation({
    summary: 'Items across every board the caller can see: by name, assignee, done, date range, board/workspace; keyset-paged',
  })
  crossBoard(@CurrentAuth() auth: AuthContext, @Body() dto: CrossBoardQueryDto) {
    return this.itemQuery.query(auth, dto);
  }
}
