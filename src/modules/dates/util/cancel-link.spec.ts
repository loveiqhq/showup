import { CancelLinkGoneCause, cancelLinkGoneCause } from './cancel-link';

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
