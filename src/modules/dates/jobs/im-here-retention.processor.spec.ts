import { Logger } from '@nestjs/common';

import {
  ImHereRetentionProcessor,
  PURGE_EXPIRED_POINTS,
} from './im-here-retention.processor';

describe('ImHereRetentionProcessor (Date 03: the point goes after a year, the fact stays)', () => {
  beforeEach(() => jest.spyOn(Logger.prototype, 'log').mockImplementation());
  afterEach(() => jest.restoreAllMocks());

  it('clears the point and accuracy of rows stored before the one-year cutoff, stamping when', async () => {
    const query = jest.fn().mockResolvedValue([[{ id: 'a' }, { id: 'b' }], 2]);
    const processor = new ImHereRetentionProcessor({ query } as never);
    const now = new Date('2027-12-08T19:00:00Z');
    await expect(processor.purgeExpired(now)).resolves.toBe(2);
    expect(query).toHaveBeenCalledWith(PURGE_EXPIRED_POINTS, [
      new Date('2026-12-08T19:00:00Z'),
      now,
    ]);
  });

  it('is an UPDATE that keeps the row: never a DELETE, never the fact’s columns', () => {
    const sql = PURGE_EXPIRED_POINTS.replace(/\s+/g, ' ').trim();
    expect(sql).toMatch(/^UPDATE "date_im_here" SET/);
    expect(sql).not.toMatch(/DELETE/i);
    expect(sql).toContain('"location" = NULL');
    expect(sql).toContain('"accuracy_m" = NULL');
    expect(sql).toContain('"location_purged_at" = $2');
    expect(sql).toContain('"created_at" < $1');
    // Only rows with something left to clear, so a second run touches nothing.
    expect(sql).toContain('"location_purged_at" IS NULL');
    expect(sql).toContain(
      '("location" IS NOT NULL OR "accuracy_m" IS NOT NULL)',
    );
    for (const kept of [
      '"method"',
      '"met"',
      '"user_id"',
      '"date_id"',
      '"code_id"',
    ]) {
      expect(sql.split('WHERE')[0]).not.toContain(kept);
    }
  });

  it('runs the sweep once per job and reports how many points it cleared', async () => {
    const query = jest.fn().mockResolvedValue([{ id: 'a' }]);
    const processor = new ImHereRetentionProcessor({ query } as never);
    await expect(processor.process()).resolves.toEqual({ purged: 1 });
    expect(query).toHaveBeenCalledTimes(1);
  });

  it('reports 0 and logs nothing when nothing is due', async () => {
    const log = jest.spyOn(Logger.prototype, 'log');
    const processor = new ImHereRetentionProcessor({
      query: jest.fn().mockResolvedValue([[], 0]),
    } as never);
    await expect(processor.process()).resolves.toEqual({ purged: 0 });
    expect(log).not.toHaveBeenCalled();
  });
});
