import { ImHereRemindersProcessor } from './im-here-reminders.processor';

describe('ImHereRemindersProcessor (SHOWUP-211)', () => {
  it('runs the sweep once and reports how many reminders it sent', async () => {
    const reminders = { sendDue: jest.fn().mockResolvedValue(4) };
    const processor = new ImHereRemindersProcessor(reminders as never);
    await expect(processor.process()).resolves.toEqual({ sent: 4 });
    expect(reminders.sendDue).toHaveBeenCalledTimes(1);
  });
});
