import * as DateEvents from './date-events';
import {
  CHANGE_AGREED,
  CHANGE_EXPIRED,
  CHANGE_SUGGESTED,
  changeAgreedEvent,
  changeExpiredEvent,
  changeSuggestedEvent,
  ARRIVAL_CONFIRMED,
  arrivalConfirmedEvent,
  COORDINATE_UNLOCKED,
  DATE_CANCELLED,
  DATE_COMPLETED,
  DATE_CONFIRMED,
  coordinateUnlockedEvent,
  dateCancelledEvent,
  dateCompletedEvent,
  dateConfirmedEvent,
  calloffAnsweredEvent,
  calloffRequestedEvent,
  dateCalledOffEvent,
  matchAgainAnsweredEvent,
  DATE_ENDED,
  PROBLEM_STAY_FLAGGED,
  dateEndedEvent,
  problemStayFlaggedEvent,
} from './date-events';

describe('date analytics events', () => {
  it('date_confirmed carries the id and whether a venue was attached', () => {
    expect(dateConfirmedEvent({ id: 'd1', venueId: 'v1' })).toEqual({
      eventName: DATE_CONFIRMED,
      properties: { date_id: 'd1', venue_attached: true },
    });
    expect(dateConfirmedEvent({ id: 'd2', venueId: null })).toEqual({
      eventName: DATE_CONFIRMED,
      properties: { date_id: 'd2', venue_attached: false },
    });
  });

  it('date_completed carries just the id', () => {
    expect(dateCompletedEvent({ id: 'd3' })).toEqual({
      eventName: DATE_COMPLETED,
      properties: { date_id: 'd3' },
    });
  });

  it('date_cancelled carries exactly date_id, hours_notice, entry, note_chars, partner_checked_in (Date 07, 214)', () => {
    const spec = dateCancelledEvent({
      dateId: 'd4',
      hoursNotice: 71.5,
      entry: 'cancel_link',
      noteChars: 42,
      partnerCheckedIn: true,
    });
    expect(spec).toEqual({
      eventName: DATE_CANCELLED,
      properties: {
        date_id: 'd4',
        hours_notice: 71.5,
        entry: 'cancel_link',
        note_chars: 42,
        partner_checked_in: true,
      },
    });
    // The retired fields and the message text are never in the payload.
    expect(Object.keys(spec.properties).sort()).toEqual([
      'date_id',
      'entry',
      'hours_notice',
      'note_chars',
      'partner_checked_in',
    ]);
  });

  it('coordinate_unlocked carries only minutes_before_start and cause time (an I’m here never opens the chat)', () => {
    expect(coordinateUnlockedEvent(90, 'time')).toEqual({
      eventName: COORDINATE_UNLOCKED,
      properties: { minutes_before_start: 90, cause: 'time' },
    });
    expect(COORDINATE_UNLOCKED).toBe('coordinate_unlocked');
  });

  it('the four Date 11 events carry exactly their registry payloads, never text, a place or the other person (SHOWUP-215)', () => {
    expect(calloffRequestedEvent('d6', 42)).toEqual({
      eventName: 'calloff_requested',
      properties: { date_id: 'd6', minutes_before_start: 42 },
    });
    expect(
      calloffAnsweredEvent({
        dateId: 'd6',
        answer: 'keep',
        entry: 'date_screen',
        minutesToDeadline: 30,
      }),
    ).toEqual({
      eventName: 'calloff_answered',
      properties: {
        date_id: 'd6',
        answer: 'keep',
        entry: 'date_screen',
        minutes_to_deadline: 30,
      },
    });
    expect(
      dateCalledOffEvent({
        dateId: 'd6',
        requesterCheckedIn: false,
        partnerCheckedIn: true,
        minutesBeforeStart: 12,
      }),
    ).toEqual({
      eventName: 'date_called_off',
      properties: {
        date_id: 'd6',
        requester_checked_in: false,
        partner_checked_in: true,
        minutes_before_start: 12,
      },
    });
    expect(matchAgainAnsweredEvent('d6', 'yes')).toEqual({
      eventName: 'match_again_answered',
      properties: { date_id: 'd6', answer: 'yes' },
    });
  });

  it('date_ended_in_chat is retired: no builder is exported (Date 11)', () => {
    const mod = DateEvents;
    expect(Object.keys(mod)).not.toContain('dateEndedInChatEvent');
    expect(Object.keys(mod)).not.toContain('DATE_ENDED_IN_CHAT');
  });

  it('arrival_confirmed carries exactly its 1.4.38 properties, in the registry order (Date 03, I’m here)', () => {
    const gps = arrivalConfirmedEvent({
      dateId: 'd7',
      method: 'gps',
      entry: 'coordinate_card',
      minutesVsStart: -4,
      isFirst: true,
      bothConfirmed: false,
      met: false,
    });
    expect(gps).toEqual({
      eventName: ARRIVAL_CONFIRMED,
      properties: {
        date_id: 'd7',
        method: 'gps',
        entry: 'coordinate_card',
        minutes_vs_start: -4,
        is_first: true,
        both_confirmed: false,
        met: false,
      },
    });
    expect(Object.keys(gps.properties)).toEqual([
      'date_id',
      'method',
      'entry',
      'minutes_vs_start',
      'is_first',
      'both_confirmed',
      'met',
    ]);
    expect(ARRIVAL_CONFIRMED).toBe('arrival_confirmed');
  });

  it('arrival_confirmed sends entry only for gps: a scan or a partner confirm carries null', () => {
    for (const method of ['scan', 'partner'] as const) {
      expect(
        arrivalConfirmedEvent({
          dateId: 'd7',
          method,
          entry: 'date_screen',
          minutesVsStart: 12,
          isFirst: false,
          bothConfirmed: true,
          met: true,
        }).properties,
      ).toEqual({
        date_id: 'd7',
        method,
        entry: null,
        minutes_vs_start: 12,
        is_first: false,
        both_confirmed: true,
        met: true,
      });
    }
  });

  it('arrival_confirmed never carries a coordinate, an accuracy, a distance, a code or a person id', () => {
    const e = arrivalConfirmedEvent({
      dateId: 'd7',
      method: 'scan',
      entry: null,
      minutesVsStart: 0,
      isFirst: true,
      bothConfirmed: false,
      met: true,
    });
    expect(
      Object.keys(e.properties).filter((k) =>
        /lat|lon|accur|dist|metre|meter|code|token|user|partner|place/.test(k),
      ),
    ).toEqual([]);
  });

  it('the Date 05 events carry exactly their registry properties, never a place (1.4.28)', () => {
    const suggested = changeSuggestedEvent({
      dateId: 'd1',
      suggestionId: 's1',
      kind: 'time',
      entry: 'chat_chip',
      replaces: 'theirs',
      offsetMin: 30,
      fromSearch: null,
      minutesToDeadline: 90,
      minutesBeforeStart: 120,
    });
    expect(suggested).toEqual({
      eventName: CHANGE_SUGGESTED,
      properties: {
        date_id: 'd1',
        suggestion_id: 's1',
        kind: 'time',
        entry: 'chat_chip',
        replaces: 'theirs',
        offset_min: 30,
        from_search: null,
        minutes_to_deadline: 90,
        minutes_before_start: 120,
      },
    });
    expect(
      changeSuggestedEvent({
        dateId: 'd1',
        suggestionId: 's2',
        kind: 'place',
        entry: 'coordinate_tile',
        replaces: 'none',
        offsetMin: null,
        fromSearch: true,
        minutesToDeadline: 5,
        minutesBeforeStart: 35,
      }).properties,
    ).toMatchObject({ offset_min: null, from_search: true });
    expect(
      changeAgreedEvent({
        dateId: 'd1',
        suggestionId: 's1',
        kind: 'place',
        surface: 'coordinate_card',
        secondsSinceSuggested: 61,
        minutesToDeadline: 10,
      }),
    ).toEqual({
      eventName: CHANGE_AGREED,
      properties: {
        date_id: 'd1',
        suggestion_id: 's1',
        kind: 'place',
        surface: 'coordinate_card',
        seconds_since_suggested: 61,
        minutes_to_deadline: 10,
      },
    });
    expect(changeExpiredEvent('d1', 's1', 'time')).toEqual({
      eventName: CHANGE_EXPIRED,
      properties: { date_id: 'd1', suggestion_id: 's1', kind: 'time' },
    });
  });

  it('date_ended of a Date 06 end carries checked_in_count and the six old fields', () => {
    const base = {
      dateId: 'd1',
      endReason: 'partner_no_show',
      entry: 'report',
      minutesVsStart: -5,
    };
    const props = (e: boolean, p: boolean, n: number) =>
      dateEndedEvent({
        ...base,
        enderCheckedIn: e,
        partnerCheckedIn: p,
        checkedInCount: n,
      });
    expect(props(true, false, 1)).toEqual({
      eventName: DATE_ENDED,
      properties: {
        date_id: 'd1',
        end_reason: 'partner_no_show',
        entry: 'report',
        checked_in_count: 1,
        ender_checked_in: true,
        partner_checked_in: false,
        minutes_vs_start: -5,
      },
    });
    expect(
      dateEndedEvent({ ...base, checkedInCount: 2, metConfirmed: true })
        .properties.met_confirmed,
    ).toBe(true);
    expect(props(false, false, 0).properties.checked_in_count).toBe(0);
    expect(props(true, true, 2).properties.checked_in_count).toBe(2);
  });

  it('date_ended of a timed-out date omits the two per-person flags', () => {
    expect(
      dateEndedEvent({
        dateId: 'd9',
        endReason: 'timed_out',
        entry: 'auto_switch',
        checkedInCount: 1,
        minutesVsStart: 120,
      }),
    ).toEqual({
      eventName: DATE_ENDED,
      properties: {
        date_id: 'd9',
        end_reason: 'timed_out',
        entry: 'auto_switch',
        checked_in_count: 1,
        minutes_vs_start: 120,
      },
    });
  });

  it('problem_stay_flagged carries the date and the minutes', () => {
    expect(problemStayFlaggedEvent('d1', 12)).toEqual({
      eventName: PROBLEM_STAY_FLAGGED,
      properties: { date_id: 'd1', minutes_vs_start: 12 },
    });
  });
});
