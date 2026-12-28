import {
  BadRequestException,
  ConflictException,
  Injectable,
} from '@nestjs/common';

import { AccountGoneService } from '../dates/account-gone.service';
import { User, UserStatus } from '../users/entities/user.entity';
import { UsersService } from '../users/users.service';
import { AuditService } from './audit.service';
import { TokenService } from './token.service';

@Injectable()
export class AccountService {
  constructor(
    private readonly users: UsersService,
    private readonly tokens: TokenService,
    private readonly audit: AuditService,
    private readonly dates: AccountGoneService,
  ) {}

  /**
   * Story 2.6: move the account to `deletion_pending`, log out everywhere, and audit. The timed
   * final purge (anonymize) runs later via a scheduled job (Epic 17); `UsersService.anonymize`
   * already implements the scrub.
   *
   * Refused with 409 `date_active` while a date is on (Date 12, SHOWUP-219): deleting would be a free
   * way out of it. The body's `name` is the other person's first name, for the app's alert.
   */
  async requestDeletion(user: User): Promise<void> {
    const partnerName = await this.dates.activeDatePartner(user.id);
    if (partnerName !== null) {
      throw new ConflictException({
        statusCode: 409,
        code: 'date_active',
        error: 'date_active',
        message: 'You can delete your account once your date has ended',
        name: partnerName,
      });
    }
    await this.users.requestDeletion(user);
    await this.tokens.revokeAllForUser(user.id);
    await this.audit.record('account.delete_requested', user.id);
  }

  async cancelDeletion(user: User): Promise<void> {
    if (user.status !== UserStatus.DeletionPending) {
      throw new BadRequestException('No pending deletion to cancel');
    }
    await this.users.cancelDeletion(user);
    await this.audit.record('account.delete_cancelled', user.id);
  }
}
