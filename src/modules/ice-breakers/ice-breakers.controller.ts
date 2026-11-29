import { Controller, Get } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';

import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { User } from '../users/entities/user.entity';
import { IceBreakersResponseDto } from './dto/ice-breakers.dto';
import { IceBreakersService } from './ice-breakers.service';

/**
 * Match Mate's ice breakers (Date 10, SHOWUP-201). Its own endpoint, not part of `/me/date`, which the
 * app polls every 15 s; the list is long-lived and the client caches it per date. Tag `dates`, beside
 * the rest of a date's calls.
 */
@ApiTags('dates')
@ApiBearerAuth()
@Controller('ice-breakers')
export class IceBreakersController {
  constructor(private readonly iceBreakers: IceBreakersService) {}

  @Get()
  @ApiOperation({ operationId: 'listIceBreakers' })
  @ApiOkResponse({ type: IceBreakersResponseDto })
  async list(@CurrentUser() user: User): Promise<IceBreakersResponseDto> {
    return { items: await this.iceBreakers.list(user.locale) };
  }
}
