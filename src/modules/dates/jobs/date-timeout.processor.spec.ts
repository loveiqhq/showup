import { DateTimeoutProcessor } from './date-timeout.processor';

describe('DateTimeoutProcessor (SHOWUP-200)', () => {
  it('closes the account-gone dates first, then the due ones, once each', async () => {
    const order: string[] = [];
    const timeouts = {
      closeDue: jest.fn(() => (order.push('due'), Promise.resolve(3))),
    };
    const gone = {
      closeOrphaned: jest.fn(() => (order.push('gone'), Promise.resolve(1))),
    };
    const processor = new DateTimeoutProcessor(timeouts as any, gone as any);
    await expect(processor.process()).resolves.toEqual({ gone: 1, closed: 3 });
    expect(order).toEqual(['gone', 'due']);
  });
});
