import { ConflictException } from '@nestjs/common';

import type { ReviewBlockService } from '../reviews/review-block.service';
import { SearchPassType } from './entities/search-pass.entity';
import { SearchService } from './search.service';

/**
 * Review 01's block on `pass` (SHOWUP-203): a blocked person's pass is refused BEFORE anything is
 * read or written, so no row is stored and no one else's like is declined. Only the guard is under
 * test, so the service is built without its other collaborators.
 */
function build(assertNotBlocked: jest.Mock) {
  const query = jest.fn();
  const getRepository = jest.fn();
  const service = Object.create(SearchService.prototype) as SearchService;
  Object.assign(service, {
    reviewBlock: { assertNotBlocked } as unknown as ReviewBlockService,
    db: { query, getRepository },
  });
  return { service, query, getRepository };
}

describe('SearchService.pass and the review block', () => {
  const dto = {
    targetUserId: 'someone',
    passType: SearchPassType.NotInterested,
  };

  it('refuses a blocked person first: nothing is looked up or written', async () => {
    const refusal = new ConflictException({ code: 'review_pending' });
    const { service, query, getRepository } = build(
      jest.fn().mockRejectedValue(refusal),
    );
    await expect(service.pass('me', dto)).rejects.toBe(refusal);
    expect(getRepository).not.toHaveBeenCalled();
    expect(query).not.toHaveBeenCalled();
  });

  it('asks the guard for the viewer, and carries on when it lets them through', async () => {
    const guard = jest.fn().mockResolvedValue(undefined);
    const { service, query, getRepository } = build(guard);
    getRepository.mockReturnValue({
      exists: jest.fn().mockResolvedValue(true),
    });
    query.mockResolvedValue([]);
    await expect(service.pass('me', dto)).resolves.toBeUndefined();
    expect(guard).toHaveBeenCalledWith('me');
    expect(query).toHaveBeenCalled();
  });
});
