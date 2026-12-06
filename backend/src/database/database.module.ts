import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { HealthController } from '../health.controller';

@Module({
  controllers: [HealthController],
  imports: [
    TypeOrmModule.forRootAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (configService: ConfigService) => ({
        type: 'mysql',
        host: configService.get<string>('database.host'),
        port: configService.get<number>('database.port'),
        username: configService.get<string>('database.username'),
        password: configService.get<string>('database.password'),
        database: configService.get<string>('database.name'),
        autoLoadEntities: true,
        // Le schéma smartticket_v1 est déjà créé par database/smartticket_schema_v1.sql.
        // TypeORM ne doit jamais modifier les tables automatiquement.
        synchronize: false,
        logging: false,
      }),
    }),
  ],
})
export class DatabaseModule {}
