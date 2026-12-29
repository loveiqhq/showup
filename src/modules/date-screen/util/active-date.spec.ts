import { CancelEntry } from '../../dates/util/date-cancel';
import { SearchProfileDto } from '../../search/dto/search.dto';
import { EndCase } from '../../dates/util/date-close';
import { EndReason } from '../../dates/util/date-end';
import { DateStatus } from '../../dates/util/date-lifecycle';
import {
  endedOutcomeOf,
  sharedInOrder,
  toActiveDate,
  unreadOf,
} from './active-date';
import { ImHereMethod } from '../../dates/util/im-here';
import type { ImHereState, ImHereWindowState } from '../../dates/util/im-here';

const VIEWER = 'viewer';
const PARTNER = 'partner';
const at = (iso: string) => new Date(iso);

const partner = (over: Partial<SearchProfileDto> = {}): SearchProfileDto => ({
  userId: PARTNER,
  name: 'Leonie',
  age: 28,
  distanceKm: 1,
  district: 'Neukölln',
  meetAt: '2026-11-03T18:00:00.000Z',
  meetDay: 'today',
  attendedCount: 4,
  motivation: 'long_term',
  vibes: ['coffee_chat', 'nature_walk', 'fun_playful'],
  photos: [{ url: 'https://cdn/p1.jpg' }, { url: 'https://cdn/p2.jpg' }],
  prompts: [],
  essentials: {},
  howILive: {},
  interests: ['reading', 'hiking', 'brunch'],
  ...over,
});

describe('sharedInOrder', () => {
  it('keeps what both have, in the match’s order', () => {
    expect(sharedInOrder(['a', 'b', 'c'], ['c', 'a'])).toEqual(['a', 'c']);
  });

  it('is empty when the viewer has none', () => {
    expect(sharedInOrder(['a'], [])).toEqual([]);
  });
});

describe('unreadOf', () => {
  const msg = (senderId: string, iso: string, reason = 'running_late') => ({
    senderId,
    reason,
    body: `body ${iso}`,
    createdAt: at(iso),
  });

  it('counts only the other person’s messages newer than the read time, and previews the newest', () => {
    const unread = unreadOf(
      [
        msg(PARTNER, '2026-11-03T16:00:00Z'),
        msg(VIEWER, '2026-11-03T16:05:00Z'),
        msg(PARTNER, '2026-11-03T16:10:00Z', 'on_my_way'),
        msg(PARTNER, '2026-11-03T16:20:00Z', 'cant_find'),
      ],
      VIEWER,
      at('2026-11-03T16:01:00Z'),
    );
    expect(unread).toEqual({
      count: 2,
      reason: 'cant_find',
      body: 'body 2026-11-03T16:20:00Z',
      sentAt: '2026-11-03T16:20:00.000Z',
    });
  });

  it('treats a never-read thread as all unread', () => {
    expect(
      unreadOf([msg(PARTNER, '2026-11-03T16:00:00Z')], VIEWER, null)?.count,
    ).toBe(1);
  });

  it('is null when nothing from the other person is unread', () => {
    expect(
      unreadOf(
        [
          msg(VIEWER, '2026-11-03T16:30:00Z'),
          msg(PARTNER, '2026-11-03T16:00:00Z'),
        ],
        VIEWER,
        at('2026-11-03T16:00:00Z'),
      ),
    ).toBeNull();
  });
});

const MEET = new Date('2026-11-03T18:00:00Z');
const MEET_ISO = '2026-11-03T18:00:00.000Z';

describe('endedOutcomeOf (Date 02)', () => {
  const ended = {
    id: 'd1',
    status: DateStatus.EndedInChat,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: VIEWER as string | null,
    scheduledAt: MEET,
    aEndSeenAt: null as Date | null,
    bEndSeenAt: null as Date | null,
  };

  it('tells the ender they ended it, and the match that the ender did', () => {
    expect(endedOutcomeOf(ended, VIEWER, 'Leonie')).toEqual({
      dateId: 'd1',
      name: 'Leonie',
      endedByYou: true,
      reason: 'chat',
      meetAt: MEET_ISO,
    });
    expect(endedOutcomeOf(ended, PARTNER, 'Max')).toEqual({
      dateId: 'd1',
      name: 'Max',
      endedByYou: false,
      reason: 'chat',
      meetAt: MEET_ISO,
    });
  });

  it('is null once that person has seen it, or for a date that did not end in the chat', () => {
    expect(
      endedOutcomeOf({ ...ended, aEndSeenAt: new Date() }, VIEWER, 'Leonie'),
    ).toBeNull();
    expect(
      endedOutcomeOf({ ...ended, aEndSeenAt: new Date() }, PARTNER, 'Max'),
    ).not.toBeNull();
    expect(
      endedOutcomeOf(
        { ...ended, status: DateStatus.Cancelled },
        VIEWER,
        'Leonie',
      ),
    ).toBeNull();
  });
});

describe('endedOutcomeOf (Date 06, R3)', () => {
  const ended = {
    id: 'd1',
    status: DateStatus.Ended,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: VIEWER as string | null,
    scheduledAt: MEET,
    endReason: EndReason.Met as EndReason | null,
    aEndSeenAt: null as Date | null,
    bEndSeenAt: null as Date | null,
  };

  it('reports every reason to the ender, with no partner screen', () => {
    // Date 12's ender is the account that is gone: it gets no outcome (its own describe below).
    for (const reason of Object.values(EndReason).filter(
      (r) => r !== EndReason.AccountGone,
    )) {
      expect(
        endedOutcomeOf({ ...ended, endReason: reason }, VIEWER, 'Leonie'),
      ).toEqual({
        dateId: 'd1',
        name: 'Leonie',
        endedByYou: true,
        reason,
        meetAt: MEET_ISO,
      });
    }
  });

  it('gives the match the Date 08 screen from the facts at the end, with metConfirmed', () => {
    const out = (patch: Partial<typeof ended> & Record<string, unknown>) =>
      endedOutcomeOf({ ...ended, ...patch }, PARTNER, 'Max');
    expect(
      out({ endReason: EndReason.PartnerNoShow, partnerCheckedIn: false })
        ?.partnerScreen,
    ).toBe('ended_not_confirmed');
    expect(
      out({ endReason: EndReason.PartnerNoShow, partnerCheckedIn: true })
        ?.partnerScreen,
    ).toBe('ended_didnt_find');
    expect(
      out({
        endReason: EndReason.Met,
        partnerCheckedIn: true,
        viewerImHereMethod: ImHereMethod.Partner,
        endConfirmedPartner: false,
        endMetConfirmed: true,
      }),
    ).toMatchObject({ partnerScreen: 'confirmed_you', metConfirmed: true });
    expect(
      out({
        endReason: EndReason.Met,
        partnerCheckedIn: false,
        viewerImHereMethod: ImHereMethod.Partner,
        endConfirmedPartner: true,
        endMetConfirmed: false,
      }),
    ).toMatchObject({ partnerScreen: 'ended_met', metConfirmed: false });
    expect(out({ endReason: EndReason.Uncomfortable })?.partnerScreen).toBe(
      'ended_uncomfortable',
    );
  });

  it('is reported until that person marks it seen, each side on its own', () => {
    expect(
      endedOutcomeOf({ ...ended, aEndSeenAt: new Date() }, VIEWER, 'L'),
    ).toBeNull();
    expect(
      endedOutcomeOf({ ...ended, aEndSeenAt: new Date() }, PARTNER, 'M'),
    ).not.toBeNull();
    expect(
      endedOutcomeOf({ ...ended, bEndSeenAt: new Date() }, PARTNER, 'M'),
    ).toBeNull();
  });

  it('is null for a date with no end reason stored', () => {
    expect(
      endedOutcomeOf({ ...ended, endReason: null }, VIEWER, 'L'),
    ).toBeNull();
  });
});

describe('endedOutcomeOf (Date 09, timed out)', () => {
  const timedOut = {
    id: 'd9',
    status: DateStatus.TimedOut,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: null as string | null,
    scheduledAt: MEET,
    endReason: EndReason.TimedOut as EndReason | null,
    aEndCase: EndCase.You as EndCase | null,
    bEndCase: EndCase.Other as EndCase | null,
    aEndSeenAt: null as Date | null,
    bEndSeenAt: null as Date | null,
  };

  it('gives both people Date 09, each with their own case: C owes a review, D does not', () => {
    for (const [viewer, name, endCase, reviewPending] of [
      [VIEWER, 'Leonie', 'you', true],
      [PARTNER, 'Max', 'other', false],
    ] as const) {
      expect(endedOutcomeOf(timedOut, viewer, name)).toEqual({
        dateId: 'd9',
        name,
        endedByYou: false,
        reason: 'timed_out',
        partnerScreen: 'date_timed_out',
        metConfirmed: false,
        endCase,
        reviewPending,
        meetAt: MEET_ISO,
      });
    }
  });

  it('is null once that person has seen it, each side on its own', () => {
    expect(
      endedOutcomeOf({ ...timedOut, aEndSeenAt: new Date() }, VIEWER, 'L'),
    ).toBeNull();
    expect(
      endedOutcomeOf({ ...timedOut, aEndSeenAt: new Date() }, PARTNER, 'M'),
    ).not.toBeNull();
  });
});

describe('endedOutcomeOf (Date 12, account gone)', () => {
  const gone = {
    id: 'd12',
    status: DateStatus.Ended,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: PARTNER,
    scheduledAt: MEET,
    endReason: EndReason.AccountGone,
    partnerCheckedIn: true,
    aEndCase: EndCase.GoneHere,
    aEndSeenAt: null,
    bEndSeenAt: null,
  };

  it('is the remaining person’s screen with no review, and nothing for the account that is gone', () => {
    expect(endedOutcomeOf(gone, VIEWER, 'Leonie')).toEqual({
      dateId: 'd12',
      name: 'Leonie',
      endedByYou: false,
      reason: 'account_gone',
      partnerScreen: 'date_partner_account_gone',
      metConfirmed: false,
      endCase: 'gone_here',
      reviewPending: false,
      meetAt: MEET_ISO,
    });
    expect(endedOutcomeOf(gone, PARTNER, 'Max')).toBeNull();
  });
});

describe('endedOutcomeOf (Date 07, cancelled)', () => {
  const cancelled = {
    id: 'date-1',
    status: DateStatus.Cancelled,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: null as string | null,
    scheduledAt: MEET,
    cancelledById: VIEWER as string | null,
    cancelEntry: 'cancel_link' as CancelEntry | null,
    cancelMessage: 'Something came up, so sorry.' as string | null,
    partnerCheckedIn: false as boolean | null,
    aEndSeenAt: null,
    bEndSeenAt: null,
  };

  it('reports it to both people: endedByYou for the canceller only, who never gets the message back', () => {
    expect(endedOutcomeOf(cancelled, VIEWER, 'Leonie')).toEqual({
      dateId: 'date-1',
      name: 'Leonie',
      endedByYou: true,
      reason: 'cancelled',
      meetAt: MEET_ISO,
      cancelEntry: 'cancel_link',
    });
    expect(endedOutcomeOf(cancelled, PARTNER, 'Max')).toEqual({
      dateId: 'date-1',
      name: 'Max',
      endedByYou: false,
      reason: 'cancelled',
      meetAt: MEET_ISO,
      cancelMessage: 'Something came up, so sorry.',
      youWereHere: false,
      cancelEntry: 'cancel_link',
    });
  });

  it('youWereHere is the other person’s stored I’m here; no message omits cancelMessage', () => {
    const here = endedOutcomeOf(
      { ...cancelled, partnerCheckedIn: true, cancelMessage: null },
      PARTNER,
      'Max',
    );
    expect(here?.youWereHere).toBe(true);
    expect(here).not.toHaveProperty('cancelMessage');
    // A cancel from before the fact was stored reads as not here.
    expect(
      endedOutcomeOf({ ...cancelled, partnerCheckedIn: null }, PARTNER, 'M')
        ?.youWereHere,
    ).toBe(false);
  });

  it('sends no partnerScreen, and is reported until each side has seen it', () => {
    expect(
      endedOutcomeOf(cancelled, PARTNER, 'Max')?.partnerScreen,
    ).toBeUndefined();
    expect(
      endedOutcomeOf({ ...cancelled, bEndSeenAt: new Date() }, PARTNER, 'M'),
    ).toBeNull();
    expect(
      endedOutcomeOf({ ...cancelled, bEndSeenAt: new Date() }, VIEWER, 'L'),
    ).not.toBeNull();
  });

  it('ignores a cancel from before Date 07 and a quiet dev end (no entry stored)', () => {
    expect(
      endedOutcomeOf({ ...cancelled, cancelEntry: null }, PARTNER, 'M'),
    ).toBeNull();
  });
});

describe('toActiveDate', () => {
  const base = {
    dateId: 'date-1',
    scheduledAt: at('2026-11-03T18:00:00Z'),
    venue: { name: 'Cafe Krone', address: 'Oranienstrasse 42, Kreuzberg' },
    partner: partner(),
    distanceMeters: 1200 as number | null,
    viewer: {
      motivation: 'long_term' as string | null,
      vibes: ['fun_playful', 'coffee_chat'],
      interests: ['hiking', 'reading', 'cooking'],
    },
    unread: null,
    chatTutorialSeen: false,
    coordinateUnlockedAt: null as Date | null,
    meetDay: 'today' as const,
    endsEnabled: true,
    partnerShowUp: { confirmed: 4, counted: 5 },
    suggestedTime: false,
    cantMakeIt: false,
    imHere: {
      state: 'none' as ImHereState,
      met: false,
      window: 'before' as ImHereWindowState,
      opensAt: '2026-11-03T17:50:00.000Z',
      closesAt: '2026-11-03T18:30:00.000Z',
      partnerHere: false,
      partnerHereAt: null as string | null,
      iceBreakerId: null as string | null,
    },
  };

  it('carries the I’m here block as built, with only its R5 keys (Date 03)', () => {
    const block = {
      state: 'both' as ImHereState,
      met: true,
      window: 'open' as ImHereWindowState,
      opensAt: '2026-11-03T17:50:00.000Z',
      closesAt: '2026-11-03T18:30:00.000Z',
      partnerHere: true,
      partnerHereAt: '2026-11-03T17:52:00.000Z',
      iceBreakerId: 'ib_007',
    };
    // Anything else on the source object never reaches the payload.
    const leaky = {
      ...block,
      method: 'scan',
      location: { type: 'Point', coordinates: [13.37, 52.5] },
      accuracyM: 12,
      distanceMeters: 31,
      codeId: 'abc',
      confirmedById: PARTNER,
    };
    const d = toActiveDate({
      ...base,
      imHere: leaky,
      now: at('2026-11-03T18:00:00Z'),
    });
    expect(d.imHere).toEqual(block);
    expect(Object.keys(d.imHere).sort()).toEqual(
      [
        'closesAt',
        'iceBreakerId',
        'met',
        'opensAt',
        'partnerHere',
        'partnerHereAt',
        'state',
        'window',
      ].sort(),
    );
    const json = JSON.stringify(d.imHere);
    for (const banned of [
      'method',
      'location',
      'accuracy',
      'distance',
      'code',
      'confirmedBy',
      `"${PARTNER}"`,
      '13.37',
    ]) {
      expect(json).not.toContain(banned);
    }
  });

  it('locks coordination more than 90 minutes before and unlocks at meet − 1:30', () => {
    const locked = toActiveDate({ ...base, now: at('2026-11-03T16:29:59Z') });
    expect(locked.coordinateOpen).toBe(false);
    expect(locked.unlockAt).toBe('2026-11-03T16:30:00.000Z');
    expect(
      toActiveDate({ ...base, now: at('2026-11-03T16:30:00Z') }).coordinateOpen,
    ).toBe(true);
  });

  it('stays open before meet − 1:30 on a stamp an old arrival check-in set (it never relocks)', () => {
    const early = at('2026-11-03T15:00:00Z');
    const stamp = at('2026-11-03T14:59:00Z');
    expect(
      toActiveDate({ ...base, now: early, coordinateUnlockedAt: stamp })
        .coordinateOpen,
    ).toBe(true);
    expect(
      toActiveDate({ ...base, now: early, coordinateUnlockedAt: null })
        .coordinateOpen,
    ).toBe(false);
  });

  it('carries the ends switch from its source, and no cancel penalty (retired by SHOWUP-214)', () => {
    const now = at('2026-11-03T15:00:00Z');
    const on = toActiveDate({ ...base, now });
    expect(on.endsEnabled).toBe(true);
    expect(on).not.toHaveProperty('cancelPenaltyPoints');
    expect(toActiveDate({ ...base, now, endsEnabled: false }).endsEnabled).toBe(
      false,
    );
  });

  it('an I’m here never opens the chat early: before meet − 1:30 only a stamp does (Date 03, R4)', () => {
    const early = at('2026-11-03T15:00:00Z');
    const confirmed = {
      ...base.imHere,
      state: 'both' as ImHereState,
      met: true,
      partnerHere: true,
      partnerHereAt: '2026-11-03T14:59:00.000Z',
    };
    expect(
      toActiveDate({ ...base, now: early, imHere: confirmed }).coordinateOpen,
    ).toBe(false);
  });

  it('carries only the shared vibes and interests, in the match’s order', () => {
    const d = toActiveDate({ ...base, now: at('2026-11-03T15:00:00Z') });
    expect(d.sharedVibes).toEqual(['coffee_chat', 'fun_playful']);
    expect(d.sharedInterests).toEqual(['reading', 'hiking']);
  });

  it('sends both motivations, so the app shows the intent line only when they are equal', () => {
    const d = toActiveDate({
      ...base,
      viewer: { ...base.viewer, motivation: 'casual' },
      now: at('2026-11-03T15:00:00Z'),
    });
    expect(d.motivations).toEqual({ you: 'casual', them: 'long_term' });
  });

  it('builds the match summary from the partner’s profile, first photo only', () => {
    const d = toActiveDate({ ...base, now: at('2026-11-03T15:00:00Z') });
    expect(d.match).toEqual({
      userId: PARTNER,
      name: 'Leonie',
      age: 28,
      district: 'Neukölln',
      distanceKm: 1,
      photoUrl: 'https://cdn/p1.jpg',
      attendedCount: 4,
      showUp: { confirmed: 4, counted: 5 },
    });
    expect(d.place).toEqual({
      name: 'Cafe Krone',
      address: 'Oranienstrasse 42, Kreuzberg',
    });
    expect(d.meetAt).toBe('2026-11-03T18:00:00.000Z');
    expect(d.meetDay).toBe('today');
  });

  it('carries no old arrival fields: checkedIn and arrival are retired for imHere (Date 03)', () => {
    const d = toActiveDate({ ...base, now: at('2026-11-03T17:55:00Z') });
    expect(d).not.toHaveProperty('checkedIn');
    expect(d).not.toHaveProperty('arrival');
    expect(d).not.toHaveProperty('anyCommittedCheckIn');
  });

  it('leaves out what the partner hid or never gave, and an unknown distance', () => {
    const d = toActiveDate({
      ...base,
      partner: partner({ age: undefined, district: undefined, photos: [] }),
      distanceMeters: null,
      venue: null,
      now: at('2026-11-03T15:00:00Z'),
    });
    expect(d.match).toEqual({
      userId: PARTNER,
      name: 'Leonie',
      attendedCount: 4,
      showUp: { confirmed: 4, counted: 5 },
    });
    expect(d.place).toBeNull();
    expect(JSON.stringify(d)).not.toContain('"age"');
  });

  it('rounds a known distance under 1 km to 0, as Search does', () => {
    const d = toActiveDate({
      ...base,
      distanceMeters: 400,
      now: at('2026-11-03T15:00:00Z'),
    });
    expect(d.match.distanceKm).toBe(0);
  });

  describe('changeAllowed (R3, R11)', () => {
    const change = (slots: string[]) => ({
      cutoffAt: '2026-11-03T17:30:00.000Z',
      allowed: true,
      slots,
      pending: [],
    });
    const slots = ['2026-11-03T18:30:00.000Z'];
    const allowedAt = (iso: string, over: Record<string, unknown> = {}) =>
      toActiveDate({
        ...base,
        change: change(slots),
        now: at(iso),
        ...over,
      }).changeAllowed;

    it('is false for a server with no change block', () => {
      expect(
        toActiveDate({ ...base, now: at('2026-11-03T12:00:00Z') })
          .changeAllowed,
      ).toBe(false);
    });

    it('is false with no later slot', () => {
      expect(
        toActiveDate({
          ...base,
          change: change([]),
          now: at('2026-11-03T12:00:00Z'),
        }).changeAllowed,
      ).toBe(false);
    });

    it('is false once either person has a stored I’m here', () => {
      const here = { ...base.imHere, state: 'you' as ImHereState };
      expect(allowedAt('2026-11-03T12:00:00Z', { imHere: here })).toBe(false);
      const theirs = { ...base.imHere, partnerHere: true };
      expect(allowedAt('2026-11-03T12:00:00Z', { imHere: theirs })).toBe(false);
    });

    it('closes at exactly meet − 0:45 and is open a second before', () => {
      expect(allowedAt('2026-11-03T17:15:00Z')).toBe(false);
      expect(allowedAt('2026-11-03T17:14:59Z')).toBe(true);
    });
  });

  it('carries the cancel link’s gone state and its cause, and no callOff key (R7, R12)', () => {
    const now = at('2026-11-03T15:00:00Z');
    const open = toActiveDate({ ...base, now });
    expect(open.cancelLinkGone).toBe(false);
    expect(open.cancelLinkGoneCause).toBeNull();
    expect(Object.keys(open)).not.toContain('callOff');
    const suggested = toActiveDate({ ...base, suggestedTime: true, now });
    expect(suggested.cancelLinkGone).toBe(true);
    expect(suggested.cancelLinkGoneCause).toBe('suggested_time');
    const both = toActiveDate({
      ...base,
      suggestedTime: true,
      cantMakeIt: true,
      now,
    });
    expect(both.cancelLinkGoneCause).toBe('cant_make_it');
  });
});

describe('endedOutcomeOf (Date 11, called off together and the expired request)', () => {
  const calledOff = {
    id: 'date-1',
    status: DateStatus.CalledOff,
    userAId: VIEWER,
    userBId: PARTNER,
    endedById: null as string | null,
    scheduledAt: MEET,
    aEndSeenAt: null as Date | null,
    bEndSeenAt: null as Date | null,
    callOff: {
      requesterId: VIEWER,
      requesterCheckedIn: true as boolean | null,
      partnerCheckedIn: false as boolean | null,
      requesterMatchAgain: 'yes' as 'yes' | 'no' | null,
      partnerMatchAgain: 'no' as 'yes' | 'no' | null,
    },
  };

  it('reports called_off to both people, never as ended by either', () => {
    for (const [who, name] of [
      [VIEWER, 'Leonie'],
      [PARTNER, 'Max'],
    ] as const) {
      const out = endedOutcomeOf(calledOff, who, name);
      expect(out).toMatchObject({
        dateId: 'date-1',
        name,
        endedByYou: false,
        reason: 'called_off',
        meetAt: MEET_ISO,
      });
      expect(out).not.toHaveProperty('partnerScreen');
      expect(out).not.toHaveProperty('cancelMessage');
    }
  });

  it('youWereHere is the VIEWER’s own stored I’m here at the Agree (K versus J)', () => {
    expect(endedOutcomeOf(calledOff, VIEWER, 'L')?.youWereHere).toBe(true);
    expect(endedOutcomeOf(calledOff, PARTNER, 'M')?.youWereHere).toBe(false);
    expect(
      endedOutcomeOf(
        {
          ...calledOff,
          callOff: { ...calledOff.callOff, partnerCheckedIn: null },
        },
        PARTNER,
        'M',
      )?.youWereHere,
    ).toBe(false);
  });

  it('matchAgain is the viewer’s OWN answer only, and absent with none', () => {
    expect(endedOutcomeOf(calledOff, VIEWER, 'L')?.matchAgain).toBe('yes');
    expect(endedOutcomeOf(calledOff, PARTNER, 'M')?.matchAgain).toBe('no');
    const none = endedOutcomeOf(
      {
        ...calledOff,
        callOff: { ...calledOff.callOff, requesterMatchAgain: null },
      },
      VIEWER,
      'L',
    );
    expect(none).not.toHaveProperty('matchAgain');
    // Nothing in either outcome carries the other person's answer or the word for it.
    expect(
      JSON.stringify(endedOutcomeOf(calledOff, VIEWER, 'L')),
    ).not.toContain('"no"');
  });

  it('is reported until each side has seen it, and never without its request row', () => {
    expect(
      endedOutcomeOf({ ...calledOff, bEndSeenAt: new Date() }, PARTNER, 'M'),
    ).toBeNull();
    expect(
      endedOutcomeOf({ ...calledOff, bEndSeenAt: new Date() }, VIEWER, 'L'),
    ).not.toBeNull();
    expect(
      endedOutcomeOf({ ...calledOff, callOff: null }, VIEWER, 'L'),
    ).toBeNull();
  });

  it('an expired request is a cancel: calloff_expired with endedByYou for the requester (L), the message for the match', () => {
    const expired = {
      id: 'date-1',
      status: DateStatus.Cancelled,
      userAId: VIEWER,
      userBId: PARTNER,
      endedById: null as string | null,
      scheduledAt: MEET,
      cancelledById: VIEWER as string | null,
      cancelEntry: 'calloff_expired' as CancelEntry | null,
      cancelMessage: "I can't make it today" as string | null,
      partnerCheckedIn: false as boolean | null,
      aEndSeenAt: null,
      bEndSeenAt: null,
    };
    expect(endedOutcomeOf(expired, VIEWER, 'Leonie')).toEqual({
      dateId: 'date-1',
      name: 'Leonie',
      endedByYou: true,
      reason: 'cancelled',
      meetAt: MEET_ISO,
      cancelEntry: 'calloff_expired',
    });
    expect(endedOutcomeOf(expired, PARTNER, 'Max')).toMatchObject({
      endedByYou: false,
      cancelEntry: 'calloff_expired',
      cancelMessage: "I can't make it today",
      youWereHere: false,
    });
  });
});
