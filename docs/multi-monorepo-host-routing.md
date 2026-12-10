# Multi-Monorepo Host Routing

HomeLab nginx terminates public TLS and selects a monorepo by hostname. Each monorepo's nginx routes app paths inside that hostname. Containers in a monorepo reach Postgres at `postgres:5432`.

## Connect a monorepo to HomeLab

Both stacks must use the same Docker Engine. Create the shared Docker network once.

```sh
docker network create homelab-ingress
```

In the monorepo's `.env`, set `REPO_HOST` to the public hostname and `PROTOCOL=https`. Give each monorepo a distinct `MONOREPO_INGRESS_ALIAS`. The default is `monorepo-example-project-gateway`. Use the same alias in the corresponding HomeLab nginx upstream. If you choose a different network name, set `INGRESS_NETWORK` in both stacks.

From the monorepo root, start production with the ingress override.

```sh
./build.prod.sh --ingress --wait
```

The override removes the monorepo gateway's host port and joins it to the shared network. Only gateway containers need to join that network. nginx uses the unique alias to reach the correct monorepo even when its container is recreated. [Compose networking](https://docs.docker.com/compose/how-tos/networking/)

In HomeLab, put a certificate covering the public hostname and its key in the external TLS volume referenced by Compose. Point the public DNS entry at the address managed by HomeLab DDNS. For a Cloudflare-proxied hostname, set **Full (strict)** after establishing origin TLS. Zone-wide mode requires valid origin TLS for every proxied hostname. [Cloudflare certificate requirements](https://developers.cloudflare.com/ssl/origin-configuration/ssl-modes/full-strict/)

Use HomeLab's `scripts/reload-nginx.sh` with the public API health URL to check the edge configuration, reload nginx and verify HTTPS. To exercise the health route, frontend page and JavaScript through the public endpoint, run this from the monorepo root with the app base paths from `.env`.

```sh
python3 scripts/smoke-production.py https://mono-repo.example.com \
  --web-path web-app-1 --api-path server-app-1
```

## Local development and multiple checkouts

The base Compose file publishes nginx on `127.0.0.1:${PORT}`. Choose a distinct port for each checkout that needs its own local URL. Use distinct Compose project names for independent stacks. Compose defaults to the checkout directory name. Set `COMPOSE_PROJECT_NAME` in `.env` if directory names are the same, or use `docker compose -p <project-name>` consistently. Keep an existing project's name to keep using its database volume. [Compose project names](https://docs.docker.com/compose/how-tos/project-name/)

Postgres stays on the project network by default. For host database tools, add the loopback-only database override and use `LOCAL_DATABASE_URL` from `.env`. Set a distinct `POSTGRES_HOST_PORT` for each checkout that enables it.

```sh
docker compose -f docker-compose.yml -f docker-compose.host-db.yml up -d postgres
```
