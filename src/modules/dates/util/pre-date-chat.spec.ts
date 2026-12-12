import {
  CHAT_OPENS_MINUTES_BEFORE,
  ChatReason,
  SENDABLE_REASONS,
  chatOpensAt,
  chatWindowError,
  isChatOpen,
  isUniqueViolation,
} from './pre-date-chat';
import { QueryFailedError } from 'typeorm';

describe('pre-date chat rules (SHOWUP-115)', () => {
  const scheduledAt = new Date('2026-07-14T20:00:00.000Z');

  describe('chatOpensAt', () => {
    it('opens ~1.5 hours (90 min) before the date', () => {
      expect(chatOpensAt(scheduledAt).toISOString()).toBe(
        '2026-07-14T18:30:00.000Z',
      );
    });

    it('derives the offset from the tunable constant', () => {
      const opens = chatOpensAt(scheduledAt).getTime();
      expect(scheduledAt.getTime() - opens).toBe(
        CHAT_OPENS_MINUTES_BEFORE * 60_000,
      );
    });
  });

  describe('isChatOpen', () => {
    it('is closed well before the window', () => {
      expect(isChatOpen(scheduledAt, new Date('2026-07-14T17:00:00Z'))).toBe(
        false,
      );
    });

    it('is closed one minute before it opens', () => {
      expect(isChatOpen(scheduledAt, new Date('2026-07-14T18:29:00Z'))).toBe(
        false,
      );
    });

    it('is open exactly at the opening moment', () => {
      expect(isChatOpen(scheduledAt, new Date('2026-07-14T18:30:00Z'))).toBe(
        true,
      );
    });

    it('stays open right up to the date', () => {
      expect(isChatOpen(scheduledAt, new Date('2026-07-14T19:59:00Z'))).toBe(
        true,
      );
    });

    it('is open before the window on a stamp (an old arrival check-in set some; an I’m here never does)', () => {
      const early = new Date('2026-07-14T17:00:00Z');
      expect(
        isChatOpen(scheduledAt, early, new Date('2026-07-14T16:59:00Z')),
      ).toBe(true);
      expect(isChatOpen(scheduledAt, early, null)).toBe(false);
      expect(
        chatWindowError(scheduledAt, early, new Date('2026-07-14T16:59:00Z')),
      ).toBeNull();
      expect(chatWindowError(scheduledAt, early, null)).not.toBeNull();
    });

    it('stays open during/after the scheduled time (status ends it, not the clock)', () => {
      expect(isChatOpen(scheduledAt, new Date('2026-07-14T20:30:00Z'))).toBe(
        true,
      );
    });
  });

  describe('chatWindowError', () => {
    it('returns null once the chat is open', () => {
      expect(
        chatWindowError(scheduledAt, new Date('2026-07-14T18:45:00Z')),
      ).toBeNull();
    });

    it('explains when the chat will open if it is too early', () => {
      const error = chatWindowError(
        scheduledAt,
        new Date('2026-07-14T12:00:00Z'),
      );
      expect(error).toContain('opens about 90 minutes before');
      expect(error).toContain('2026-07-14T18:30:00.000Z');
    });
  });

  describe('ChatReason', () => {
    it("is the registry's §40 chat_reason, in grid order (Date 02)", () => {
      expect(Object.values(ChatReason)).toEqual([
        'on_my_way',
        'arrived',
        'cant_find',
        'when_arrive',
        'change_time',
        'change_place',
        'running_late',
        'cant_make_it',
      ]);
    });

    it('sends every reason but the two that open the Date 05 picker', () => {
      expect([...SENDABLE_REASONS].sort()).toEqual(
        [
          'arrived',
          'cant_find',
          'cant_make_it',
          'on_my_way',
          'running_late',
          'when_arrive',
        ].sort(),
      );
      expect(SENDABLE_REASONS.has(ChatReason.ChangeTime)).toBe(false);
      expect(SENDABLE_REASONS.has(ChatReason.ChangePlace)).toBe(false);
    });
  });

  describe('isUniqueViolation (Date 02 J: two sends of one message at once)', () => {
    it("is Postgres's unique violation, 23505", () => {
      expect(
        isUniqueViolation(
          new QueryFailedError('INSERT', [], { code: '23505' } as never),
        ),
      ).toBe(true);
    });

    it('is not another database error, or an error that never reached the database', () => {
      expect(
        isUniqueViolation(
          new QueryFailedError('INSERT', [], { code: '23503' } as never),
        ),
      ).toBe(false);
      expect(isUniqueViolation(new Error('23505'))).toBe(false);
      expect(isUniqueViolation(undefined)).toBe(false);
    });
  });
});
