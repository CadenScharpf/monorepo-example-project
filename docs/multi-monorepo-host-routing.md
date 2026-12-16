# Multi-Monorepo Host Routing

A shared Cloudflare Tunnel terminates public HTTPS at Cloudflare and forwards to a private host nginx listener. That nginx selects a monorepo by its explicitly registered hostname. Each monorepo's nginx routes app paths inside that hostname. Containers in a monorepo reach Postgres at `postgres:5432`.

## Connect a monorepo to a shared tunnel edge

A checkout is not automatically public. Use a separate explicit hostname and an app-specific gateway alias; the example project is a template, not a registered public site. The shared edge is operated by the host, not by individual app repos.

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

Register the exact public hostname in the host edge configuration and point its upstream at the app gateway alias. On the existing shared tunnel, create an explicit published application route to the private edge service (for example, `http://homelab-edge:8082`) and preserve the public HTTP Host header. Use the tunnel's proxied DNS target, not a wildcard or a public origin IP. Cloudflare serves the public certificate; the private origin listener uses HTTP on the isolated connector network. Do not open host/router ports, run app-specific tunnels or DDNS, or install per-app origin certificates. The host owns trusted connector-peer validation and forwarding-header handling; never attach app workloads to the connector's private origin network. [Cloudflare published applications](https://developers.cloudflare.com/tunnel/concepts/routing/)

Deploy the host nginx configuration through its reviewed release workflow rather than manually editing a production checkout. Verify public HTTPS and the application's behavior. To exercise the health route, frontend page and JavaScript through the public endpoint, run this from the monorepo root with the app base paths from `.env`.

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
