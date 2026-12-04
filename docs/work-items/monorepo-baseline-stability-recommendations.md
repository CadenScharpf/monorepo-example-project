# Monorepo Baseline Stability Recommendations

Keep the Docker-first development model, the `apps/` and `packages/` layout, pnpm workspaces, and Turborepo. Use nginx as the browser gateway and Compose service DNS for traffic between containers. Before reusing the repo as a starter, verify that a fresh checkout can start, reload the frontend through the gateway, build and serve both production apps, and consume a shared workspace package. [Monorepo design](../monorepo-framework-philosophy.md)

## Local networking and port ownership

On December 4, 2026, the `portfolio` Compose project owned host ports `18080` and `5432`, both requested by this repo. A request to `localhost:18080/web-app-1/` reached the portfolio gateway and returned `404`. In an isolated stack, publishing nginx on `127.0.0.1:18082` served the web page, its JavaScript bundle, and the API health route using workspace port `3000` for React and `18081` for Express. [Compose configuration](../../docker-compose.yml) · [Development overlay](../../docker-compose.dev.yml)

| Endpoint | Role in local development |
| --- | --- |
| `127.0.0.1:${PORT}` on the host | Docker publishes `nginx:80`. Use a free host port, such as `18082` when available. |
| `workspace:3000` | React dev server in the checkout tested. Set this internal port in `.env.example`, which currently uses the same `18080` as the host gateway. |
| `workspace:18081` | Express dev server. The direct `/health` route is available through nginx as `/server-app-1/health`. |
| Workspace ports `19226` and `19228` | Node inspector listeners. VS Code can forward them for external debugger clients. |
| `postgres:5432` | Database address for services on `dbnet`. Host database tools can use an optional loopback port. |

- Bind the local gateway to loopback and derive the browser launch URL from the configured gateway address. Remove the stale `18080` **Nginx Proxy** label from the workspace port attributes. Keep app and inspector tunnels opt-in where direct access is needed. If the spec supports a remote Docker host, document forwarding `nginx:80` and using the actual local address shown by VS Code. [Dev container config](../../.devcontainer/devcontainer.json) · [Debug launch config](../../.vscode/launch.json) · [VS Code port forwarding](https://code.visualstudio.com/docs/devcontainers/containers#_forwarding-or-publishing-a-port)
- Attach `workspace` to `dbnet` alongside `appnet`. In the current topology, the workspace returned `ENOTFOUND` for `postgres` even though Postgres was healthy. Joining `dbnet` allowed a SQL query to succeed. Make host Postgres publishing opt-in and loopback-only for local tools. Keep database state in the project-scoped named volume. [Compose networks and volumes](../../docker-compose.yml) · [Development overlay](../../docker-compose.dev.yml)
- Remove fixed `container_name` settings and use Compose service names in nginx upstreams. Give simultaneous checkouts distinct Compose project names and different published gateway ports so they can coexist. [Compose service discovery](https://docs.docker.com/compose/how-tos/networking/) · [Compose project names](https://docs.docker.com/compose/how-tos/project-name/)

### Acceptance criteria

- Two checkouts can run concurrently on different configured gateway ports. Each returns its own `/web-app-1/` page and `/server-app-1/health` JSON from the host, and the VS Code browser launch opens the matching address.
- The workspace resolves `postgres` and completes `SELECT 1` using `DATABASE_URL`. Postgres is reachable from host tools only when explicitly published.

## Development startup and debugging

The lifecycle hook starts a detached `pnpm dev`, and the `Dev:Run` task can start a second copy. The startup script may also launch another Turbo process when just one app is unhealthy. Its hardcoded loopback fallbacks and the VS Code health tasks probe the workspace, where a healthy app can coexist with a broken or occupied host gateway. [Startup script](../../scripts/dev-startup.sh) · [VS Code tasks](../../.vscode/tasks.json)

- Give a single foreground task ownership of `pnpm dev`. Let the dev container start infrastructure and install dependencies. Have the task show app output, report an early process exit, and stop the process tree it started. Remove the duplicate detached start path and broad process-name cleanup once the task owns the lifecycle. [Dev container lifecycle](../../.devcontainer/devcontainer.json) · [Root development command](../../package.json)
- Give direct app readiness, nginx routing from the workspace, and the published URL from the host their own explicit probes. Remove fixed-port fallbacks. Add a root quickstart that shows how to copy `.env.example` to `.env` before opening the container, start or restart watchers, find the browser URL, and check logs. Update the workflow guide and VS Code tasks to match. [Environment example](../../.env.example) · [Workflow guide](../repo/dev-workflow-modes.md)
- Pass the Node inspector flag to the Express application process. With the current `NODE_OPTIONS`, the `tsx` watcher opened `19228` and the app process logged `address already in use`. Use a browser debugger for React breakpoints. The frontend Node inspector belongs to the build process. [API dev script](../../apps/server-app-1/package.json) · [Debugger profiles](../../.vscode/launch.json)

### Acceptance criteria

- A fresh checkout can follow the quickstart with Docker and VS Code. A watcher crash is visible, restarting the task creates a single listener per app, and stopping it releases the app ports.
- The host check identifies an unavailable gateway even when both internal app checks pass. The API debugger hits a breakpoint in `src/index.ts`, and the browser debugger hits a breakpoint in `App.js`.

## React hot reload through nginx

A bind-mounted `App.js` edit rebuilt the bundle on Linux. The browser-facing WebSocket request timed out because CRA sent it to `/<web-base>/ws`, nginx preserved the prefixed URI, and webpack-dev-server listened on `/ws`. An exact nginx rewrite to `/ws` returned `101 Switching Protocols` and delivered a new Webpack hash after the next edit. [React dev script](../../apps/web-app-1/package.json) · [nginx routes](../../apps/nginx/templates/proxy.conf.template) · [CRA WebSocket client configuration](https://github.com/facebook/create-react-app/blob/v5.0.1/packages/react-scripts/config/webpackDevServer.config.js#L76-L84) · [Webpack dev server WebSocket default](https://github.com/webpack/webpack-dev-server/blob/v4.15.2/lib/Server.js#L1508-L1514)

- Add a dev-only nginx location that maps `/<web-base>/ws` to `/ws` and preserves the WebSocket upgrade headers. Preserve the frontend prefix for other dev requests. Keep `WDS_SOCKET_PORT=0` during the CRA transition so the client follows the browser page’s port. [Webpack client port selection](https://github.com/webpack/webpack-dev-server/blob/v4.15.2/client-src/utils/createSocketURL.js#L129-L142)
- Use `WATCHPACK_POLLING` on hosts where Webpack misses source edits. Treat filesystem events and the WebSocket connection as separate checks. Verify the mount and watcher behavior on each supported platform, including Docker Desktop or WSL if the spec includes them. [Watchpack polling configuration](https://github.com/webpack/watchpack/blob/v2.4.4/lib/DirectoryWatcher.js#L16-L22)
- Plan a move from CRA to Vite for this client-side React example. Carry forward tests for the app base path, JavaScript assets, and hot reload through nginx when changing the frontend tooling. [React’s CRA deprecation and migration guidance](https://react.dev/blog/2025/02/14/sunsetting-create-react-app)

### Acceptance criteria

- Through the configured host gateway, the HMR socket upgrades with `101` and a browser displays a supported `App.js` edit without a manual reload. Repeat this after changing the published gateway port.

## Production routes and runtime images

Both production images built and the proxied API health endpoint returned `200`. The frontend HTML also returned `200`, but its generated `/static/js/...` URL returned `404`. Requesting that asset under `/web-app-1/` returned SPA fallback HTML. The frontend build’s public base path and the upstream filesystem path need to agree. [Web app scripts](../../apps/web-app-1/package.json) · [nginx routes](../../apps/nginx/templates/proxy.conf.template)

- Set the public app base path at build time and include it in the Turbo build inputs. Configure nginx and the static server so requests under that prefix resolve to the compiled files. Use the SPA fallback for client routes and return `404` for missing assets. [Turbo build configuration](../../turbo.json)
- Keep pruned multi-stage builds. Ship a static runtime for the frontend and the compiled entry point plus production dependencies for the API. Start those runtimes directly and use a non-root user. The API image produced by the current build still contained `tsx` and ran as UID `0`. [Dockerfile](../../Dockerfile)
- Keep TLS verification enabled for registry downloads and Node requests. Make the workspace Docker socket mount opt-in, and run normal Compose operations from the host checkout against the intended project. Scope service environment variables to their consumers so nginx and the frontend receive only the settings they use. [Dockerfile](../../Dockerfile) · [Workspace mounts](../../docker-compose.dev.yml) · [Docker daemon security](https://docs.docker.com/engine/security/#docker-daemon-attack-surface)

### Acceptance criteria

- A production browser smoke test loads the document and a real generated JavaScript and CSS asset through nginx with the expected content types. The API health route succeeds through the same gateway, and a missing asset returns `404`.
- Both runtime containers start as non-root. Development tools are absent from the API image, and a clean image build succeeds with TLS verification enabled.

## Prisma migrations and shared packages

- Remove `--skip-generate` from `db:migrate`. Prisma schema validation passed, but Prisma 7 rejected that flag. Commit an initial migration, run client generation explicitly, and use `migrate deploy` for deployment. Verify the migration workflow against an empty database. [Database scripts](../../packages/database/package.json) · [Prisma CLI reference](https://www.prisma.io/docs/orm/reference/prisma-cli-reference#migrate-dev)
- Choose a shared UI package contract that the web build can consume. Importing the current `@repo/ui/button` export exposed raw TSX that CRA failed to compile. Either export compiled JavaScript and declarations from the workspace package or use a frontend toolchain that supports consuming its TSX source. Declare React as a peer dependency and align the package’s development version and types with the app. [UI package](../../packages/ui/package.json) · [React app dependencies](../../apps/web-app-1/package.json)

### Acceptance criteria

- The committed migrations create the schema in a fresh Postgres database and a second deployment reports the schema up to date. Client generation succeeds in the supported workspace runtime.
- The web app imports and renders a real shared component. An edit to that component is reflected through the supported local workflow, and the production build succeeds with the workspace dependency declared in the app manifest.

## Toolchain and CI

The workspace build, two unit tests, lint tasks, and both production image builds passed in the isolated Linux stack. The web build emitted a Turbo warning because its `build/` output is missing from the cache configuration. The repo has no checked-in CI workflow covering installs, container builds, or the routes above. [Turbo task graph](../../turbo.json) · [Root scripts and package manager](../../package.json)

- Use the declared pnpm version in development, CI, and Docker. Use a frozen install and the root pnpm lockfile as the dependency contract. Resolve the Turbo version from locked tooling, including during pruning, and remove the leftover app-level npm lockfile and duplicate root tool declarations. [Root package manifest](../../package.json) · [Dockerfile](../../Dockerfile) · [App npm lockfile](../../apps/web-app-1/package-lock.json)
- Declare `build/**` for the CRA build task, or the matching output directory once the frontend tool changes. Make build-time environment inputs explicit and ensure test and lint commands cover the apps as well as the shared packages. [Turbo task configuration](../../turbo.json) · [Turbo task documentation](https://turborepo.dev/docs/crafting-your-repository/configuring-tasks)
- Add CI for a clean frozen install, lint, headless unit tests, workspace builds, both production images, gateway smoke tests, and applying migrations to a fresh database. Keep an explicit development check for a nondefault host gateway port, an HMR update, and an edit to a consumed workspace package. [Turborepo CI guidance](https://turborepo.dev/docs/crafting-your-repository/constructing-ci)

### Acceptance criteria

- A clean CI run exercises both images and fails on a broken API route, missing browser asset, or invalid initial migration. A cached frontend build restores the browser assets when the output directory starts empty.

## Suggested implementation order

1. Resolve host port ownership, fix the workspace database network, and verify the gateway from the host.
2. Fix the HMR socket route and give startup, logging, and debugging a single repeatable workflow.
3. Fix production asset routing, simplify the runtime images, and complete the Prisma migration and shared-package contracts.
4. Pin the toolchain and add CI gates. Schedule the CRA-to-Vite migration against the gateway and shared-package checks.
