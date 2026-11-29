import { Injectable } from '@nestjs/common';
import { DataSource } from 'typeorm';

import { IceBreakerDto } from './dto/ice-breakers.dto';
import { IceBreaker } from './ice-breaker.entity';
import { textFor } from './util/ice-breaker-text';

@Injectable()
export class IceBreakersService {
  constructor(private readonly db: DataSource) {}

  /** The active questions in id order, each in the viewer's language. */
  async list(locale: string): Promise<IceBreakerDto[]> {
    const rows = await this.db.getRepository(IceBreaker).find({
      where: { active: true },
      order: { id: 'ASC' },
    });
    return rows.map((r) => ({ id: r.id, text: textFor(r, locale) }));
  }
}
