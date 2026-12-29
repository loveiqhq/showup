import { Injectable } from '@nestjs/common';
import { DataSource } from 'typeorm';

import { EndReason } from './util/date-end';
import { DateStatus } from './util/date-lifecycle';
import { RecordDateRow, showUpRecordOf } from './util/show-up-record';

interface RecordSqlRow {
  status: DateStatus;
  user_a_id: string;
  user_b_id: string;
  scheduled_at: Date;
  cancelled_by_id: string | null;
  end_reason: EndReason | null;
  ended_by_id: string | null;
  ended_at: Date | null;
  a_confirmed_happened: boolean;
  b_confirmed_happened: boolean;
  here_user_ids: string[];
}

/** One person's show-up record (R10): the last 5 counted dates, read in one query. */
@Injectable()
export class ShowUpRecordService {
  constructor(private readonly db: DataSource) {}

  async recordFor(
    userId: string,
  ): Promise<{ confirmed: number; counted: number }> {
    const rows = await this.db.query<RecordSqlRow[]>(
      `SELECT d."status", d."user_a_id", d."user_b_id", d."scheduled_at", d."cancelled_by_id",
              d."end_reason", d."ended_by_id", d."ended_at",
              d."a_confirmed_happened", d."b_confirmed_happened",
              COALESCE(array_agg(h."user_id"::text) FILTER (WHERE h."user_id" IS NOT NULL), '{}'::text[]) AS "here_user_ids"
         FROM "dates" d
         LEFT JOIN "date_im_here" h ON h."date_id" = d."id"
        WHERE (d."user_a_id" = $1::uuid OR d."user_b_id" = $1::uuid)
          AND d."status" <> 'confirmed'
        GROUP BY d."id"`,
      [userId],
    );
    const mapped: RecordDateRow[] = rows.map((r) => ({
      status: r.status,
      userAId: r.user_a_id,
      userBId: r.user_b_id,
      scheduledAt: new Date(r.scheduled_at),
      cancelledById: r.cancelled_by_id,
      endReason: r.end_reason,
      endedById: r.ended_by_id,
      endedAt: r.ended_at ? new Date(r.ended_at) : null,
      aConfirmedHappened: r.a_confirmed_happened,
      bConfirmedHappened: r.b_confirmed_happened,
      hereUserIds: r.here_user_ids,
    }));
    return showUpRecordOf(mapped, userId);
  }
}
