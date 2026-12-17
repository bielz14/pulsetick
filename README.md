# PulseTick — High-Load Ticketing Platform

A microservice ticketing platform built for flash sales (target: **5,000+ RPS**): thousands of
buyers hit the same hall at once, every seat can be sold only once, and every browser sees
seat status change live.

## Architecture

```
                       ┌──────────────── Nginx gateway ────────────────┐
 browser ──HTTP/WS──►  │ /api/booking/*   /api/*        /ws/*      /   │
                       └──────┬─────────────┬─────────────┬────────┬───┘
                              ▼             ▼             ▼        ▼
                      booking-node    core-symfony   realtime-node  frontend
                      Fastify+Redis   Symfony+PgSQL  Socket.io      React+TS
                              │             ▲  │          ▲
                              └──► RabbitMQ ┘  └──► RabbitMQ ─┘
```

| Service | Stack | Responsibility |
|---|---|---|
| `services/booking-node` | Node.js, TypeScript, Fastify, Redis | Hot path: virtual waiting room (Redis Sorted Sets), atomic seat locks (`SET NX EX` + Lua), publishes `SeatReserved` / `SeatReleased`. No direct database access. |
| `services/core-symfony` | PHP 8.3, Symfony 7, Doctrine, PostgreSQL 16 | Source of truth: orders, payments, tickets, JWT auth. Consumes seat events with Symfony Messenger; publishes its own events through a transactional outbox. |
| `services/realtime-node` | Node.js, TypeScript, Socket.io | Broadcasts live seat status to browsers, batching updates per hall. |
| `frontend` | React, TypeScript, Vite | Waiting room, hall map, checkout. |

## Engineering highlights

- **No synchronous calls on the hot path.** Services talk only through RabbitMQ
  (topic exchange `pulsetick.events`); event schemas live in
  [`docs/api-contracts/events.json`](docs/api-contracts/events.json) and are checked by contract tests.
- **Idempotency everywhere.** Every consumer deduplicates by `eventId`; payment endpoints
  require an idempotency key; payment webhooks are signature-checked.
- **Transactional outbox** in the core, so a database commit and its event are never out of sync.
- **Hold lifecycle.** Seat holds expire in Redis and in the database (expirer + scheduled maintenance),
  so abandoned checkouts free seats automatically.
- **Auth.** JWT RS256 issued by the core (LexikJWT + refresh tokens, login throttling);
  booking and realtime services verify tokens with the public key only.
- **Resilience.** Node services retry RabbitMQ on startup; failed messages go to retry queues and a DLQ.
- **Observability.** Prometheus metrics; k6 spike test in [`load-tests/`](load-tests/booking-spike.js).

More detail: [`docs/architecture.md`](docs/architecture.md), auth contract:
[`docs/api-contracts/auth.md`](docs/api-contracts/auth.md).

## Run locally

Requirements: Docker with Docker Compose.

```bash
cp .env.example .env          # adjust NGINX_PORT if port 80 is taken
make up                       # docker compose up -d --build
```

Then open `http://localhost` (or `http://localhost:<NGINX_PORT>`). The Vite dev server is also
available at `http://localhost:5173`.

Useful commands: `make logs`, `make down`, `make load-test` (needs k6).

## Tests

```bash
# core-symfony: PHPUnit (unit, functional, integration, contract)
docker compose exec core-symfony php bin/phpunit

# booking-node: integration tests against real Redis and RabbitMQ
# (the contract file and test brokers are passed in explicitly)
docker compose run --rm --no-deps \
  -v "$PWD/docs/api-contracts:/docs/api-contracts:ro" \
  -e TEST_RABBITMQ_URL=amqp://guest:guest@rabbitmq:5672/pulsetick-test \
  -e TEST_REDIS_URL=redis://redis:6379/15 \
  -e RABBITMQ_MANAGEMENT_URL=http://rabbitmq:15672 \
  booking-node npm run test:integration
```

## Production

The production setup (prebuilt images, one role per server: PostgreSQL, Redis, RabbitMQ,
core API, workers, booking, realtime, gateway, monitoring) lives in a separate repository:
[bielz14/pulsetick-prod](https://github.com/bielz14/pulsetick-prod).
