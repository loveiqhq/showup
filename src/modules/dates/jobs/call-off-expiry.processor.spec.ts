import { CallOffExpiryProcessor } from './call-off-expiry.processor';

describe('CallOffExpiryProcessor (Date 11)', () => {
  it('runs the sweep once and reports how many requests it expired', async () => {
    const callOffs = { expireDue: jest.fn().mockResolvedValue(2) };
    const processor = new CallOffExpiryProcessor(callOffs as never);
    await expect(processor.process()).resolves.toEqual({ expired: 2 });
    expect(callOffs.expireDue).toHaveBeenCalledTimes(1);
  });
});
