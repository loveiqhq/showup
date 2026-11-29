import 'reflect-metadata';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';

import { DevDatePartnerEndsDto } from './date-dev.controller';

async function errorsFor(reason: unknown) {
  return validate(plainToInstance(DevDatePartnerEndsDto, { reason }));
}

describe('DevDatePartnerEndsDto (SHOWUP-200 M-2)', () => {
  it.each(['met', 'partner_no_show', 'uncomfortable'])(
    'accepts the Date 06 reason %s',
    async (reason) => {
      expect(await errorsFor(reason)).toHaveLength(0);
    },
  );

  it('refuses the system reason timed_out: no partner ends a date that way', async () => {
    expect(await errorsFor('timed_out')).toHaveLength(1);
  });
});
