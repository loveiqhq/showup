import type { Repository } from 'typeorm';

import { User, UserStatus } from './entities/user.entity';
import { UsersService } from './users.service';

describe('UsersService.anonymize', () => {
  it('scrubs the person and the free text they left on a cancelled date (Date 07)', async () => {
    const query = jest.fn().mockResolvedValue(undefined);
    const save = jest.fn((u: User) => Promise.resolve(u));
    const service = new UsersService({
      query,
      save,
    } as unknown as Repository<User>);
    const user = { id: 'u1', phone: '+49170', email: 'a@b.c' } as User;

    const out = await service.anonymize(user);

    expect(query).toHaveBeenCalledWith(
      expect.stringContaining('"cancel_message" = NULL'),
      ['u1'],
    );
    expect(out).toMatchObject({
      phone: null,
      email: null,
      displayName: 'Deleted user',
      status: UserStatus.Deleted,
    });
  });
});
