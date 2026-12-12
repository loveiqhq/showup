import { DateImHere } from './entities/date-im-here.entity';
import { anyConfirmed, confirmedUserIds } from './im-here-confirmed';

const A = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const B = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

describe('confirmedUserIds (Date 03, R3: confirmed = a stored I’m here)', () => {
  it('is the people with a row in date_im_here, whatever the method', async () => {
    const em = {
      find: jest.fn().mockResolvedValue([{ userId: A }, { userId: B }]),
    };
    const ids = await confirmedUserIds(em as never, 'd1');
    expect([...ids].sort()).toEqual([A, B]);
    expect(em.find).toHaveBeenCalledWith(DateImHere, {
      where: { dateId: 'd1' },
      select: { userId: true },
    });
  });

  it('is empty when nobody is here yet', async () => {
    const em = { find: jest.fn().mockResolvedValue([]) };
    expect((await confirmedUserIds(em as never, 'd1')).size).toBe(0);
  });
});

describe('anyConfirmed', () => {
  it('asks whether the date has any I’m here row', async () => {
    const em = { exists: jest.fn().mockResolvedValue(true) };
    await expect(anyConfirmed(em as never, 'd1')).resolves.toBe(true);
    expect(em.exists).toHaveBeenCalledWith(DateImHere, {
      where: { dateId: 'd1' },
    });
  });
});
