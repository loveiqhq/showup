import { Logger } from '@nestjs/common';

import { ArrivalRetentionProcessor } from './arrival-retention.processor';

describe('ArrivalRetentionProcessor (the old check-in table, kept until it is dropped)', () => {
  beforeEach(() => jest.spyOn(Logger.prototype, 'log').mockImplementation());
  afterEach(() => jest.restoreAllMocks());

  it('deletes the old rows stored before the one-year cutoff, by a parameter', async () => {
    const query = jest
      .fn()
      .mockResolvedValue([[{ id: 'a' }, { id: 'b' }, { id: 'c' }], 3]);
    const processor = new ArrivalRetentionProcessor({ query } as never);
    await expect(
      processor.deleteExpired(new Date('2027-06-15T12:00:00Z')),
    ).resolves.toBe(3);
    const [sql, params] = query.mock.calls[0] as [string, Date[]];
    expect(sql).toMatch(/^DELETE FROM "date_arrival_check_ins"/);
    expect(sql).toMatch(/"checked_in_at" < \$1/);
    expect(params).toEqual([new Date('2026-06-15T12:00:00Z')]);
  });

  it('runs the sweep once per job and reports how many rows it removed', async () => {
    const query = jest.fn().mockResolvedValue([{ id: 'a' }, { id: 'b' }]);
    const processor = new ArrivalRetentionProcessor({ query } as never);
    await expect(processor.process()).resolves.toEqual({ deleted: 2 });
    expect(query).toHaveBeenCalledTimes(1);
  });

  it('reports 0 and logs nothing when nothing is due', async () => {
    const log = jest.spyOn(Logger.prototype, 'log');
    const processor = new ArrivalRetentionProcessor({
      query: jest.fn().mockResolvedValue([[], 0]),
    } as never);
    await expect(processor.process()).resolves.toEqual({ deleted: 0 });
    expect(log).not.toHaveBeenCalled();
  });
});
