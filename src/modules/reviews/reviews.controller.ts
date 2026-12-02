import {
  Body,
  Controller,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';

import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { User } from '../users/entities/user.entity';
import {
  SubmitReviewDto,
  SubmitReviewResponseDto,
} from './dto/submit-review.dto';
import { ReviewsService } from './reviews.service';

@ApiTags('dates')
@ApiBearerAuth()
@Controller()
export class ReviewsController {
  constructor(private readonly reviews: ReviewsService) {}

  /**
   * Send the caller's review of an ended date (Review 01, SHOWUP-203). Body: the answers the screen
   * showed, and nothing else. One review per person per date: a second send answers 200 with
   * `reviewSent: true` and stores nothing, so a retry after a lost response is safe. 409 with a body
   * `code` of `date_not_ended`, `not_on_date`, `review_not_required` or `review_variant_unsupported`;
   * 400 when an answer is missing, malformed or was not asked.
   */
  @Post('dates/:id/review')
  @ApiOperation({ operationId: 'submitReview' })
  @HttpCode(200)
  @ApiOkResponse({ type: SubmitReviewResponseDto })
  async submit(
    @CurrentUser() user: User,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: SubmitReviewDto,
  ): Promise<SubmitReviewResponseDto> {
    return this.reviews.submit(id, user.id, dto);
  }
}
