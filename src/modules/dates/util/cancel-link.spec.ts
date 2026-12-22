import type { EntityManager } from 'typeorm';

import { ChangeKind } from '../entities/date-change-suggestion.entity';
import {
  CancelLinkGoneCause,
  cancelLinkGoneCause,
  cancelLinkGoneCauseFor,
  sentCantMakeIt,
  sentTimeSuggestion,
} from './cancel-link';

describe('cancelLinkGoneCause (Date 01 update, R7)', () => {
  it('is null while neither has happened', () => {
    expect(
      cancelLinkGoneCause({ suggestedTime: false, cantMakeIt: false }),
    ).toBeNull();
  });

  it('names the suggested time', () => {
    expect(
      cancelLinkGoneCause({ suggestedTime: true, cantMakeIt: false }),
    ).toBe(CancelLinkGoneCause.SuggestedTime);
  });

  it('names I can’t make it today', () => {
    expect(
      cancelLinkGoneCause({ suggestedTime: false, cantMakeIt: true }),
    ).toBe(CancelLinkGoneCause.CantMakeIt);
  });

  it('prefers I can’t make it today when both happened', () => {
    expect(cancelLinkGoneCause({ suggestedTime: true, cantMakeIt: true })).toBe(
      CancelLinkGoneCause.CantMakeIt,
    );
  });
});

describe('sentTimeSuggestion / sentCantMakeIt (shared by the Date screen and the cancel route)', () => {
  it('counts only the viewer’s own time suggestions, in any status', () => {
    expect(
      sentTimeSuggestion([{ senderId: 'me', kind: ChangeKind.Time }], 'me'),
    ).toBe(true);
    expect(
      sentTimeSuggestion([{ senderId: 'them', kind: ChangeKind.Time }], 'me'),
    ).toBe(false);
    expect(
      sentTimeSuggestion([{ senderId: 'me', kind: ChangeKind.Place }], 'me'),
    ).toBe(false);
  });

  it('counts only the viewer’s own I can’t make it today', () => {
    expect(
      sentCantMakeIt([{ senderId: 'me', reason: 'cant_make_it' }], 'me'),
    ).toBe(true);
    expect(
      sentCantMakeIt([{ senderId: 'them', reason: 'cant_make_it' }], 'me'),
    ).toBe(false);
    expect(
      sentCantMakeIt([{ senderId: 'me', reason: 'running_late' }], 'me'),
    ).toBe(false);
  });
});

describe('cancelLinkGoneCauseFor (the cancel route’s read)', () => {
  const emWith = (suggestions: object[], messages: object[]) =>
    ({
      find: jest.fn((entity: { name: string }) =>
        Promise.resolve(
          entity.name === 'DateChangeSuggestion' ? suggestions : messages,
        ),
      ),
    }) as unknown as EntityManager;

  it('is null with neither fact', async () => {
    expect(await cancelLinkGoneCauseFor(emWith([], []), 'd', 'me')).toBeNull();
  });

  it('names the suggested time, and I can’t make it today first when both', async () => {
    const time = [{ senderId: 'me', kind: ChangeKind.Time }];
    const said = [{ senderId: 'me', reason: 'cant_make_it' }];
    expect(await cancelLinkGoneCauseFor(emWith(time, []), 'd', 'me')).toBe(
      CancelLinkGoneCause.SuggestedTime,
    );
    expect(await cancelLinkGoneCauseFor(emWith([], said), 'd', 'me')).toBe(
      CancelLinkGoneCause.CantMakeIt,
    );
    expect(await cancelLinkGoneCauseFor(emWith(time, said), 'd', 'me')).toBe(
      CancelLinkGoneCause.CantMakeIt,
    );
  });
});
