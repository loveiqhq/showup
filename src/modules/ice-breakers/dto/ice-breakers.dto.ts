import { ApiProperty } from '@nestjs/swagger';

export class IceBreakerDto {
  @ApiProperty({ example: 'ib_001' })
  id: string;

  @ApiProperty({
    description:
      "The question in the viewer's language, English when there is no translation",
  })
  text: string;
}

export class IceBreakersResponseDto {
  @ApiProperty({ type: [IceBreakerDto] })
  items: IceBreakerDto[];
}
