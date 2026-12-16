# Development Workflow

This repository now uses a devcontainer-first startup model.

## How Services Start

1. Devcontainer starts the `workspace` service from Compose.
2. `runServices` starts `postgres` automatically.
3. `postCreateCommand` runs `corepack enable && pnpm install`.
4. `postStartCommand` launches `pnpm dev` (Turbo) to run app dev processes.
5. `shutdownAction: stopCompose` stops Compose services when the container stops.

## Running Alongside Other Stacks

Compose generates project-scoped container names, so this project's nginx can
run alongside nginx containers from other projects. Use distinct Compose project
names and set a different `PORT` in each checkout's `.env`. The local gateway
binds to `127.0.0.1`. Production's optional ingress override removes that host port and joins the existing shared application ingress network. Local development does not require Cloudflare, a tunnel, a public hostname, or a change to router forwarding.

The workspace connects to `postgres:5432` on the project network. For a database
client on the host, start Postgres with the loopback port override and use
`LOCAL_DATABASE_URL` from `.env`. Set a different `POSTGRES_HOST_PORT` for each
checkout that uses the override.

```sh
docker compose -f docker-compose.yml -f docker-compose.host-db.yml up -d postgres
```

After updating the Compose configuration, rebuild the devcontainer from VS Code
to recreate its services with project-scoped names.

Use service names to manage containers, for example `docker compose logs nginx`.
See [multi-monorepo configuration](../multi-monorepo-host-routing.md#local-development-and-multiple-checkouts)
for two-stack examples and database volume behavior when changing project names.

## Primary Commands

- Normal development: `pnpm dev`
- Build all: `pnpm build`
- Run tests: `pnpm test`

## Startup Verification

Use these VS Code tasks after opening the devcontainer:

- `Dev:Logs` to follow `/tmp/pnpm-dev.log` and confirm Turbo has started watchers.
- `Dev:Healthcheck` to verify both the web app and API health endpoint are reachable.

## Debug Notes

- Inspect ports come from `.env` (`WEB_APP_1_DEBUG_PORT`, `SERVER_APP_1_DEBUG_PORT`).
- Use VS Code compound launch `Debug: Web + Server`.
