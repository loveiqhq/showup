import { ConfigService } from '@nestjs/config';
import type { Repository } from 'typeorm';

import { DateEntity } from '../dates/entities/date.entity';
import { EndReason } from '../dates/util/date-end';
import { DateStatus } from '../dates/util/date-lifecycle';
import { ReviewBlockService } from './review-block.service';

const ME = 'me';
const date = (over: Partial<DateEntity> = {}) =>
  ({
    userAId: ME,
    userBId: 'other',
    status: DateStatus.Ended,
    endReason: EndReason.Met,
    endedById: ME,
    cancelledById: null,
    penaltyPoints: null,
    ...over,
  }) as DateEntity;

function build(flag: string | undefined, rows: Array<[DateEntity, boolean]>) {
  const qb = {
    addSelect: jest.fn().mockReturnThis(),
    where: jest.fn().mockReturnThis(),
    andWhere: jest.fn().mockReturnThis(),
    setParameter: jest.fn().mockReturnThis(),
    getRawAndEntities: jest.fn().mockResolvedValue({
      entities: rows.map(([d]) => d),
      raw: rows.map(([, sent]) => ({ own_review_sent: sent })),
    }),
  };
  const createQueryBuilder = jest.fn().mockReturnValue(qb);
  const get = jest.fn().mockReturnValue(flag);
  const service = new ReviewBlockService(
    { createQueryBuilder } as unknown as Repository<DateEntity>,
    { get } as unknown as ConfigService,
  );
  return { service, createQueryBuilder, qb, get };
}

describe('ReviewBlockService', () => {
  it('does nothing, and runs no query, while the switch is off', async () => {
    for (const flag of [undefined, 'false', 'yes']) {
      const { service, createQueryBuilder } = build(flag, [[date(), false]]);
      await expect(service.assertNotBlocked(ME)).resolves.toBeUndefined();
      expect(createQueryBuilder).not.toHaveBeenCalled();
    }
  });

  it('reads the switch on every call', async () => {
    const { service, get } = build(undefined, []);
    await service.assertNotBlocked(ME);
    await service.assertNotBlocked(ME);
    expect(get).toHaveBeenCalledTimes(2);
    expect(get).toHaveBeenCalledWith('REVIEW_BLOCK_ENABLED');
  });

  it('refuses an unsent normal review with 409 review_pending', async () => {
    const { service } = build('true', [[date(), false]]);
    await expect(service.assertNotBlocked(ME)).rejects.toMatchObject({
      status: 409,
      response: {
        statusCode: 409,
        code: 'review_pending',
        error: 'review_pending',
      },
    });
  });

  it('lets a person through once their own review exists', async () => {
    const { service } = build('true', [[date(), true]]);
    await expect(service.assertNotBlocked(ME)).resolves.toBeUndefined();
  });

  it('lets through a person with no ended date', async () => {
    const { service } = build('true', []);
    await expect(service.isBlocked(ME)).resolves.toBe(false);
  });

  it('does not block a variant whose review cannot be sent yet', async () => {
    const { service } = build('true', [
      [date({ endReason: EndReason.Uncomfortable }), false],
    ]);
    await expect(service.isBlocked(ME)).resolves.toBe(false);
  });

  it('asks for the ended and timed-out dates of this person in one query', async () => {
    const { service, qb } = build('true', []);
    await service.isBlocked(ME);
    expect(qb.andWhere).toHaveBeenCalledWith('d.status IN (:...statuses)', {
      statuses: [DateStatus.Ended, DateStatus.TimedOut],
    });
    expect(qb.setParameter).toHaveBeenCalledWith('userId', ME);
    expect(qb.getRawAndEntities).toHaveBeenCalledTimes(1);
  });
});
