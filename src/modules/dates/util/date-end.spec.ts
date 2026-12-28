import { DateStatus } from './date-lifecycle';
import {
  CLIENT_END_ENTRIES,
  CLIENT_END_REASONS,
  EndEntry,
  EndReason,
  dateEndsEnabled,
  endRefusal,
  minutesVsStart,
  partnerScreenFor,
} from './date-end';
import { ImHereMethod } from './im-here';

describe('dateEndsEnabled (R1)', () => {
  it('lets true and false win, whatever the environment', () => {
    expect(dateEndsEnabled({ flag: 'true', nodeEnv: 'production' })).toBe(true);
    expect(dateEndsEnabled({ flag: 'false', nodeEnv: 'development' })).toBe(
      false,
    );
  });
  it('reads the flag case-insensitively', () => {
    expect(dateEndsEnabled({ flag: 'TRUE', nodeEnv: 'production' })).toBe(true);
    expect(dateEndsEnabled({ flag: 'False', nodeEnv: 'staging' })).toBe(false);
  });
  it('is on everywhere when unset, production included (22 Nov)', () => {
    expect(dateEndsEnabled({ nodeEnv: 'production' })).toBe(true);
    expect(dateEndsEnabled({ nodeEnv: 'staging' })).toBe(true);
    expect(dateEndsEnabled({ nodeEnv: 'development' })).toBe(true);
    expect(dateEndsEnabled({})).toBe(true);
    expect(dateEndsEnabled({ flag: '', nodeEnv: 'production' })).toBe(true);
  });
});

describe('partnerScreenFor (the facts at the end, 14 Dec)', () => {
  const none = {
    viewerCheckedIn: false,
    viewerMethod: null,
    confirmedByThisEnd: false,
  };
  const own = (viewerMethod: ImHereMethod) => ({
    viewerCheckedIn: true,
    viewerMethod,
    confirmedByThisEnd: false,
  });

  it('partner_no_show: A when the viewer never tapped, B when they had', () => {
    const reason = EndReason.PartnerNoShow;
    expect(partnerScreenFor({ reason, ...none })).toBe('ended_not_confirmed');
    expect(
      partnerScreenFor({
        reason,
        viewerCheckedIn: null,
        viewerMethod: null,
        confirmedByThisEnd: null,
      }),
    ).toBe('ended_not_confirmed');
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Gps) })).toBe(
      'ended_didnt_find',
    );
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Scan) })).toBe(
      'ended_didnt_find',
    );
  });

  it('met: D only when the ender confirmed the viewer before the end', () => {
    const reason = EndReason.Met;
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Partner) })).toBe(
      'confirmed_you',
    );
  });

  it('met: C for every other case', () => {
    const reason = EndReason.Met;
    expect(partnerScreenFor({ reason, ...none })).toBe('ended_met');
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Gps) })).toBe(
      'ended_met',
    );
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Scan) })).toBe(
      'ended_met',
    );
  });

  it('met: a partner-method row inserted by this very end is C, not D', () => {
    expect(
      partnerScreenFor({
        reason: EndReason.Met,
        viewerCheckedIn: false,
        viewerMethod: ImHereMethod.Partner,
        confirmedByThisEnd: true,
      }),
    ).toBe('ended_met');
  });

  it('uncomfortable: E whatever the facts', () => {
    const reason = EndReason.Uncomfortable;
    expect(partnerScreenFor({ reason, ...none })).toBe('ended_uncomfortable');
    expect(partnerScreenFor({ reason, ...own(ImHereMethod.Partner) })).toBe(
      'ended_uncomfortable',
    );
  });
});

describe('Date 09 (timed out)', () => {
  it('maps a timed-out end to the Date 09 screen', () => {
    expect(
      partnerScreenFor({
        reason: EndReason.TimedOut,
        viewerCheckedIn: null,
        viewerMethod: null,
        confirmedByThisEnd: null,
      }),
    ).toBe('date_timed_out');
    expect(EndReason.TimedOut).toBe('timed_out');
    expect(EndEntry.AutoSwitch).toBe('auto_switch');
  });
  it('maps an account-gone end to the Date 12 screen', () => {
    expect(
      partnerScreenFor({
        reason: EndReason.AccountGone,
        viewerCheckedIn: true,
        viewerMethod: null,
        confirmedByThisEnd: null,
      }),
    ).toBe('date_partner_account_gone');
    expect(EndReason.AccountGone).toBe('account_gone');
    expect(EndEntry.AccountClosed).toBe('account_closed');
  });
  it('keeps the system values and the retired checkin_bar_link out of what a client may post', () => {
    expect([...CLIENT_END_REASONS]).toEqual([
      'met',
      'partner_no_show',
      'uncomfortable',
    ]);
    expect([...CLIENT_END_ENTRIES]).toEqual(['end_date_bar', 'report']);
  });
});

describe('endRefusal (SHOWUP-213, R5)', () => {
  const meetAt = new Date('2026-11-21T19:00:00Z');
  const at = (hhmmss: string) => new Date(`2026-11-21T${hhmmss}Z`);
  const base = {
    status: DateStatus.Confirmed,
    now: at('19:00:00'),
    meetAt,
    reason: EndReason.Met,
    enderCheckedIn: true,
    met: false,
  };

  it('refuses a date that is not confirmed, before anything else', () => {
    for (const status of [
      DateStatus.Cancelled,
      DateStatus.Ended,
      DateStatus.EndedInChat,
      DateStatus.Completed,
      DateStatus.TimedOut,
    ]) {
      expect(
        endRefusal({
          ...base,
          status,
          enderCheckedIn: false,
          now: at('18:00:00'),
        }),
      ).toBe('date_not_active');
    }
  });
  it('refuses every reason without your own I’m here, before the reason’s own rule', () => {
    for (const reason of [
      EndReason.Met,
      EndReason.PartnerNoShow,
      EndReason.Uncomfortable,
    ]) {
      expect(
        endRefusal({
          ...base,
          reason,
          enderCheckedIn: false,
          now: at('18:00:00'),
        }),
      ).toBe('not_checked_in');
    }
  });
  it('holds met back to the meet time, to the second', () => {
    expect(endRefusal({ ...base, now: at('18:59:59') })).toBe('before_meet');
    expect(endRefusal(base)).toBeNull();
    expect(endRefusal({ ...base, now: at('19:30:00') })).toBeNull();
  });
  it('lets met through when the two met for a fact, from the meet time', () => {
    expect(endRefusal({ ...base, met: true })).toBeNull();
    expect(endRefusal({ ...base, met: true, now: at('18:59:59') })).toBe(
      'before_meet',
    );
  });
  it('holds a no-show back to meet + 10, to the second', () => {
    const noShow = { ...base, reason: EndReason.PartnerNoShow };
    expect(endRefusal({ ...noShow, now: at('18:00:00') })).toBe(
      'before_no_show_time',
    );
    expect(endRefusal({ ...noShow, now: at('19:09:59') })).toBe(
      'before_no_show_time',
    );
    expect(endRefusal({ ...noShow, now: at('19:10:00') })).toBeNull();
  });
  it('never allows a no-show once met for a fact, even long after meet + 10', () => {
    const noShow = { ...base, reason: EndReason.PartnerNoShow, met: true };
    expect(endRefusal({ ...noShow, now: at('19:10:00') })).toBe(
      'met_for_a_fact',
    );
    expect(endRefusal({ ...noShow, now: at('19:00:00') })).toBe(
      'met_for_a_fact',
    );
  });
  it('does not hold an uncomfortable end to the clock', () => {
    const u = { ...base, reason: EndReason.Uncomfortable };
    expect(endRefusal({ ...u, now: at('17:00:00') })).toBeNull();
    expect(endRefusal({ ...u, met: true, now: at('17:00:00') })).toBeNull();
  });
});

describe('minutesVsStart', () => {
  const meetAt = new Date('2026-11-21T19:00:00Z');
  it('is negative before the agreed time and positive after', () => {
    expect(minutesVsStart(meetAt, new Date('2026-11-21T18:30:00Z'))).toBe(-30);
    expect(minutesVsStart(meetAt, new Date('2026-11-21T19:10:30Z'))).toBe(10);
    expect(minutesVsStart(meetAt, meetAt)).toBe(0);
  });
});
