import { ApiProperty } from '@nestjs/swagger';

/** The 409 of `POST /account/delete-request` while a date is on (Date 12, SHOWUP-219). */
export class DateActiveRefusalDto {
  @ApiProperty({ example: 'date_active' })
  code!: string;

  @ApiProperty({
    description: "The other person's first name, for the app's alert",
  })
  name!: string;
}
