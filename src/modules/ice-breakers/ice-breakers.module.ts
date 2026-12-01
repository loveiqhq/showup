import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import { IceBreaker } from './ice-breaker.entity';
import { IceBreakersController } from './ice-breakers.controller';
import { IceBreakersService } from './ice-breakers.service';

@Module({
  imports: [TypeOrmModule.forFeature([IceBreaker])],
  controllers: [IceBreakersController],
  providers: [IceBreakersService],
})
export class IceBreakersModule {}
