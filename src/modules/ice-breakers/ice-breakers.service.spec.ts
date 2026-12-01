import { DataSource } from 'typeorm';

import { IceBreaker } from './ice-breaker.entity';
import { IceBreakersService } from './ice-breakers.service';

const row = (id: string, text_en: string, text_de: string | null = null) =>
  ({ id, text_en, text_de, active: true }) as IceBreaker;

function serviceWith(rows: IceBreaker[]) {
  const find = jest.fn().mockResolvedValue(rows);
  const db = { getRepository: () => ({ find }) } as unknown as DataSource;
  return { service: new IceBreakersService(db), find };
}

describe('IceBreakersService.list', () => {
  it('reads only active rows, in id order', async () => {
    const { service, find } = serviceWith([]);
    await service.list('en');
    expect(find).toHaveBeenCalledWith({
      where: { active: true },
      order: { id: 'ASC' },
    });
  });

  it('returns {id, text} only, in English for an en user', async () => {
    const { service } = serviceWith([row('ib_001', 'One', 'Eins')]);
    expect(await service.list('en')).toEqual([{ id: 'ib_001', text: 'One' }]);
  });

  it('returns German where set and English where not, for a de user', async () => {
    const { service } = serviceWith([
      row('ib_001', 'One', 'Eins'),
      row('ib_002', 'Two'),
    ]);
    expect(await service.list('de')).toEqual([
      { id: 'ib_001', text: 'Eins' },
      { id: 'ib_002', text: 'Two' },
    ]);
  });
});
