import { Global, Module } from '@nestjs/common';
import { PresenceService } from './presence.service';
import { RealtimeGateway } from './realtime.gateway';

/**
 * WebSocket fan-out of board events and presence. Write paths never call the
 * gateway directly: they record domain events (EventsModule) and the gateway
 * consumes the committed stream.
 */
@Global()
@Module({
  providers: [RealtimeGateway, PresenceService],
  exports: [RealtimeGateway],
})
export class RealtimeModule {}
