import {
  ChangeKind,
  ChangeStatus,
} from '../entities/date-change-suggestion.entity';
import {
  agreeRefusal,
  changeStateOf,
  clockLabel,
  keepRefusal,
  messagingOpenedAt,
  pickChangeRequest,
  replacesOf,
  suggestRefusal,
  toPendingDto,
  toSuggestionDto,
  type ChangeRow,
} from './change-suggestions';

const at = (iso: string) => new Date(iso);
const ME = 'me';
const THEM = 'them';
const BINDING = at('2026-11-17T19:00:00Z');

let n = 0;
const row = (over: Partial<ChangeRow> = {}): ChangeRow => ({
  id: `s${++n}`,
  senderId: THEM,
  kind: ChangeKind.Time,
  valueTime: at('2026-11-17T19:30:00Z'),
  placeId: null,
  placeName: null,
  placeType: null,
  placeAddress: null,
  wasTime: BINDING,
  wasPlaceName: 'Cafe Krone',
  status: ChangeStatus.Pending,
  deadline: at('2026-11-17T18:15:00Z'),
  createdAt: at('2026-11-17T17:00:00Z'),
  answeredAt: null,
  replacedAt: null,
  expiredAt: null,
  expiredBindingTime: null,
  expiredBindingPlaceName: null,
  ...over,
});
const place = (over: Partial<ChangeRow> = {}) =>
  row({
    kind: ChangeKind.Place,
    valueTime: null,
    placeId: 'fixture:bar-lenz',
    placeName: 'Bar Lenz',
    placeType: 'bar',
    placeAddress: 'Lausitzer Platz 9',
    ...over,
  });

describe('suggestRefusal', () => {
  const base = {
    status: 'confirmed',
    bindingAt: BINDING,
    now: at('2026-11-17T17:00:00Z'),
    anyConfirmed: false,
  };
  it('lets a suggestion through on a confirmed date before the cutoff', () => {
    expect(suggestRefusal(base)).toBeNull();
  });
  it('refuses an ended date, the cutoff and a stored I’m here', () => {
    expect(suggestRefusal({ ...base, status: 'cancelled' })).toBe('ended');
    expect(suggestRefusal({ ...base, now: at('2026-11-17T18:15:00Z') })).toBe(
      'cutoff',
    );
    expect(suggestRefusal({ ...base, anyConfirmed: true })).toBe('checked_in');
  });
});

describe('agreeRefusal', () => {
  const base = {
    status: ChangeStatus.Pending,
    senderId: THEM,
    viewerId: ME,
    deadline: at('2026-11-17T18:15:00Z'),
    now: at('2026-11-17T17:00:00Z'),
  };
  it('lets the receiver agree to a pending one', () => {
    expect(agreeRefusal(base)).toBeNull();
  });
  it('refuses the sender, a replaced or expired one and a late one', () => {
    expect(agreeRefusal({ ...base, senderId: ME })).toBe('sender');
    expect(
      agreeRefusal({ ...base, senderId: ME, status: ChangeStatus.Agreed }),
    ).toBe('sender');
    expect(agreeRefusal({ ...base, status: ChangeStatus.Replaced })).toBe(
      'not_pending',
    );
    expect(agreeRefusal({ ...base, status: ChangeStatus.Expired })).toBe(
      'not_pending',
    );
    expect(agreeRefusal({ ...base, now: at('2026-11-17T18:15:00Z') })).toBe(
      'expired',
    );
  });
  it('knows the receiver agreeing again after it was agreed', () => {
    expect(agreeRefusal({ ...base, status: ChangeStatus.Agreed })).toBe(
      'already_agreed',
    );
  });
});

describe('replacesOf', () => {
  it('names whose open suggestion was replaced', () => {
    expect(replacesOf(null, ME)).toBe('none');
    expect(replacesOf(ME, ME)).toBe('own');
    expect(replacesOf(THEM, ME)).toBe('theirs');
  });
});

describe('keepRefusal', () => {
  const base = {
    status: ChangeStatus.Pending,
    senderId: THEM,
    viewerId: ME,
    deadline: at('2026-11-17T18:15:00Z'),
    now: at('2026-11-17T17:00:00Z'),
  };
  it('lets the receiver keep the original on a pending one, until its deadline', () => {
    expect(keepRefusal(base)).toBeNull();
    expect(keepRefusal({ ...base, now: at('2026-11-17T18:15:00Z') })).toBe(
      'expired',
    );
  });
  it('refuses the sender and every settled one, agreed included', () => {
    expect(keepRefusal({ ...base, senderId: ME })).toBe('sender');
    for (const status of Object.values(ChangeStatus)) {
      if (status === ChangeStatus.Pending) continue;
      expect(keepRefusal({ ...base, status })).toBe('not_pending');
    }
  });
});

describe('messagingOpenedAt', () => {
  // The chat opens at 17:30 for a 19:00 date.
  const early = { createdAt: at('2026-11-17T16:02:00Z') };
  const now = at('2026-11-17T17:40:00Z');
  const opened = at('2026-11-17T17:30:00Z');
  it('is meet - 1:30 for a suggestion made before it and still open then', () => {
    expect(messagingOpenedAt(row(early), null, now)).toEqual(opened);
    // Answered after messaging opened: the card and its line stay where they were.
    expect(
      messagingOpenedAt(
        row({ ...early, status: ChangeStatus.Kept, answeredAt: now }),
        null,
        now,
      ),
    ).toEqual(opened);
  });
  it('is null before messaging opens, and for one made after it', () => {
    expect(
      messagingOpenedAt(row(early), null, at('2026-11-17T17:29:59Z')),
    ).toBeNull();
    expect(messagingOpenedAt(row({ createdAt: opened }), null, now)).toBeNull();
  });
  it('is null when it was settled before messaging opened, whichever way', () => {
    const before = at('2026-11-17T17:00:00Z');
    for (const key of ['answeredAt', 'replacedAt', 'expiredAt'] as const) {
      expect(
        messagingOpenedAt(row({ ...early, [key]: before }), null, now),
      ).toBeNull();
    }
  });
  it('is null in a chat that was already open when it was made (an agreed later time)', () => {
    expect(
      messagingOpenedAt(row(early), at('2026-11-17T16:00:00Z'), now),
    ).toBeNull();
  });
  it('is null for a place', () => {
    expect(messagingOpenedAt(place(early), null, now)).toBeNull();
  });
});

describe('clockLabel', () => {
  it('is local HH:mm in the zone', () => {
    expect(clockLabel(at('2026-06-15T16:30:00Z'), 'Europe/Berlin')).toBe(
      '18:30',
    );
    expect(clockLabel(at('2026-01-15T05:05:00Z'), 'Europe/Berlin')).toBe(
      '06:05',
    );
    expect(clockLabel(at('2026-01-15T00:00:00Z'), 'UTC')).toBe('00:00');
  });
});

describe('toPendingDto / toSuggestionDto', () => {
  it('a time suggestion carries the time, no place, and the was values', () => {
    expect(toPendingDto(row({ id: 'a' }), ME)).toEqual({
      id: 'a',
      kind: 'time',
      byYou: false,
      time: '2026-11-17T19:30:00.000Z',
      wasTime: '2026-11-17T19:00:00.000Z',
      wasPlace: { name: 'Cafe Krone' },
      deadline: '2026-11-17T18:15:00.000Z',
      createdAt: '2026-11-17T17:00:00.000Z',
    });
  });

  it('a place suggestion carries the place snapshot and no time; byYou follows the sender', () => {
    const dto = toPendingDto(place({ id: 'b', senderId: ME }), ME);
    expect(dto.byYou).toBe(true);
    expect(dto.time).toBeUndefined();
    expect(dto.place).toEqual({
      placeId: 'fixture:bar-lenz',
      name: 'Bar Lenz',
      type: 'bar',
      address: 'Lausitzer Platz 9',
    });
  });

  it('wasPlace is null when no place name was stored', () => {
    expect(toPendingDto(row({ wasPlaceName: null }), ME).wasPlace).toBeNull();
  });

  it('the thread item adds the status and the history of an agreed one', () => {
    const dto = toSuggestionDto(
      row({
        status: ChangeStatus.Agreed,
        answeredAt: at('2026-11-17T17:10:00Z'),
      }),
      ME,
    );
    expect(dto.status).toBe('agreed');
    expect(dto.answeredAt).toBe('2026-11-17T17:10:00.000Z');
    expect(dto.expiredAt).toBeUndefined();
    expect(dto.expiredBindingTime).toBeUndefined();
  });

  it('an expired one carries the binding that stayed', () => {
    const dto = toSuggestionDto(
      place({
        status: ChangeStatus.Expired,
        expiredAt: at('2026-11-17T18:30:00Z'),
        expiredBindingTime: BINDING,
        expiredBindingPlaceName: 'Cafe Krone',
      }),
      ME,
    );
    expect(dto.expiredAt).toBe('2026-11-17T18:30:00.000Z');
    expect(dto.expiredBindingTime).toBe('2026-11-17T19:00:00.000Z');
  });
});

describe('pickChangeRequest', () => {
  it('is null with nothing pending from the match', () => {
    expect(pickChangeRequest([], ME)).toBeNull();
    expect(pickChangeRequest([row({ senderId: ME })], ME)).toBeNull();
    expect(
      pickChangeRequest([row({ status: ChangeStatus.Agreed })], ME),
    ).toBeNull();
  });

  it('is the match’s open time, never mine and never a place', () => {
    const theirs = row();
    expect(
      pickChangeRequest([row({ senderId: ME }), place(), theirs], ME)?.id,
    ).toBe(theirs.id);
    expect(pickChangeRequest([place()], ME)).toBeNull();
  });
});

describe('changeStateOf', () => {
  const base = {
    viewerId: ME,
    bindingAt: BINDING,
    slots: [at('2026-11-17T19:15:00Z'), at('2026-11-17T19:30:00Z')],
  };

  it('carries the cutoff, the slots and the pending list', () => {
    const pending = row({ senderId: ME });
    const state = changeStateOf({
      ...base,
      rows: [pending, row({ status: ChangeStatus.Replaced })],
    });
    expect(state.cutoffAt).toBe('2026-11-17T18:15:00.000Z');
    expect(state.slots).toEqual([
      '2026-11-17T19:15:00.000Z',
      '2026-11-17T19:30:00.000Z',
    ]);
    expect(state.pending.map((p) => p.id)).toEqual([pending.id]);
    expect(state.timeWas).toBeUndefined();
  });

  it('timeWas comes from the FIRST agreed time, never from an old agreed place', () => {
    const first = row({
      status: ChangeStatus.Agreed,
      answeredAt: at('2026-11-17T16:00:00Z'),
      wasTime: at('2026-11-17T18:00:00Z'),
    });
    const second = row({
      status: ChangeStatus.Agreed,
      answeredAt: at('2026-11-17T16:30:00Z'),
      wasTime: at('2026-11-17T18:30:00Z'),
    });
    const agreedPlace = place({
      status: ChangeStatus.Agreed,
      answeredAt: at('2026-11-17T16:10:00Z'),
    });
    const state = changeStateOf({
      ...base,
      rows: [second, agreedPlace, first],
    });
    expect(state.timeWas).toBe('2026-11-17T18:00:00.000Z');
  });
});
