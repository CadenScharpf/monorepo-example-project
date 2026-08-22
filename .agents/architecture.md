# Monorepo Template Architecture

This is a **Docker-first, template-ready monorepo framework**. When cloned, example projects are removed, leaving only the architecture and infrastructure. Use this guide to understand how new projects fit in.

## Multi-Level Architecture

### Level 1: Docker & Compose (Container Runtime)

**What it is:** Services run in Docker containers, orchestrated by Docker Compose.

**Key files:**
- `docker-compose.yml` — Defines all services (nginx gateway, postgres database, app containers)
- `Dockerfile` — Multi-stage build for all apps
- `.devcontainer/devcontainer.json` — VS Code dev container (runs workspace service)

**Services:**
- `workspace` — Main dev container (where `pnpm dev` runs)
- `postgres` — Database (PostgreSQL 16)
- `nginx` — Internal gateway (path-based routing)
- `web-app-*`, `server-app-*` — Individual app containers (only in production)

**Networks:**
- `appnet` — Apps communicate via Docker service DNS
- `dbnet` — Database access (postgres + data services)

**When you add a new app:**
1. Add a new service block in `docker-compose.yml`
2. Set container name from `.env` variable (e.g., `${MY_APP_NAME:?err}`)
3. Connect to `appnet` network
4. If the app needs the database, also connect to `dbnet`

---

### Level 2: Build Orchestration (Turbo & PNPM)

**What it is:** PNPM workspaces + Turbo orchestrate building and running all projects together.

**Key files:**
- `pnpm-workspace.yaml` — Defines workspace globs: `apps/*` and `packages/*`
- `turbo.json` — Task definitions (dev, build, test, lint, clean, db:migrate)
- `package.json` (root) — Workspace scripts and shared dependencies

**Task definitions in turbo.json:**
- `dev` — Hot-reload development (persistent, no cache)
- `build` — Production build (inputs, outputs, caching enabled)
- `test` — Run tests
- `lint` — Run linters
- `db:generate` — Generate Prisma client (dependency for build)
- `db:migrate` — Run database migrations

**When you add a new app:**
1. Create `apps/my-new-app/package.json` with:
   - `"name": "@workspace/my-new-app"` or similar
   - Scripts: `dev`, `build`, `test`, `lint`, `clean` (matching turbo.json task names)
2. Turbo automatically picks it up and includes it in `pnpm dev`, `pnpm build`, etc.

**When you add a new package:**
1. Create `packages/my-utils/package.json` with:
   - `"name": "@workspace/my-utils"`
   - Scripts if applicable
2. Apps can depend on it by adding to their `package.json`: `"@workspace/my-utils": "*"`
3. PNPM symlinks it automatically for hot reload

---

### Level 3: Node.js & Application Structure

**What it is:** Each app and package is a Node.js project with TypeScript and standard build tools.

**Apps structure:**
```
apps/my-web-app/
  package.json       # name, scripts (dev, build, test, lint, clean)
  tsconfig.json      # extends ../../packages/typescript-config/base.json
  src/               # Source code (TypeScript, React, etc.)
  public/            # Static assets (for web apps)
  dist/              # Built output (git-ignored)
```

**Packages structure:**
```
packages/my-utils/
  package.json       # name, main entry point
  tsconfig.json      # TypeScript config
  src/               # Source code
  dist/              # Built output
```

**When you add a new app/package:**
1. Create the folder and minimal `package.json`
2. Add scripts matching turbo.json task names (dev, build, test, lint, clean)
3. Set `tsconfig.json` to extend a base from `packages/typescript-config/`
4. Add source code in `src/`
5. The build outputs to `dist/` or app-specific output (e.g., `.next/` for Next.js)

---

### Level 4: Routing & Public Interface (Nginx)

**What it is:** A single nginx gateway routes browser requests to the correct internal service.

**Key file:** `apps/nginx/templates/proxy.conf.template`

**How it works:**
1. Browser requests `http://localhost:PORT/web-app-1/path`
2. Nginx forwards to `http://web-app-1:80/path` (internal Docker DNS)
3. Response comes back through nginx to the browser

**Template variables** (substituted at runtime from `.env`):
- `${REPO_HOST}` — External domain (e.g., `localhost` or `my-repo.com`)
- `${WEB_APP_1_UPSTREAM}` — Service DNS + port (e.g., `web-app-1:80`)
- `${WEB_APP_1_BASE_PATH}` — URL path (e.g., `/web-app-1`)

**When you add a new app:**
1. Add environment variables to `.env`:
   ```env
   MY_APP_NAME=my-app-container
   MY_APP_PORT=3000
   MY_APP_BASE_PATH=my-app
   MY_APP_DEBUG_PORT=9231
   ```
2. Add a location block to `proxy.conf.template`:
   ```nginx
   location /${MY_APP_BASE_PATH}/ {
       proxy_pass http://${MY_APP_UPSTREAM};
       # ... standard proxy headers
   }
   ```
3. Update docker-compose.yml `nginx` service `environment` section:
   ```yaml
   - MY_APP_UPSTREAM=${MY_APP_NAME}:3000
   ```

---

## Environment Configuration (.env)

The `.env` file is the **contract** between Docker, Compose, Turbo, and your apps.

**Standard structure:**
```env
# Monorepo identity
REPO_HOST=localhost
PORT=18080

# App 1: Web Frontend
WEB_APP_1_NAME=web-app-1-container
WEB_APP_1_PORT=80
WEB_APP_1_BASE_PATH=/web-app-1
WEB_APP_1_DEBUG_PORT=9229

# App 2: Server/API
SERVER_APP_1_NAME=server-app-1-container
SERVER_APP_1_PORT=3000
SERVER_APP_1_BASE_PATH=/server-app-1
SERVER_APP_1_DEBUG_PORT=9230

# Database
POSTGRES_DB=app_db
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
DATABASE_URL=postgresql://postgres:postgres@postgres:5432/app_db
```

**When you add a new app:**
1. Add `MY_APP_NAME`, `MY_APP_PORT`, `MY_APP_BASE_PATH`, `MY_APP_DEBUG_PORT`
2. Reference these in `docker-compose.yml` and `proxy.conf.template`
3. Your app reads relevant env vars at startup (e.g., `process.env.PORT`)

---

## The Complete Flow

### Development Mode (`pnpm dev`)

1. **Container startup** → `workspace` service starts, mounts source code, mounts `.env`
2. **Dependency install** → `postCreateCommand` runs `pnpm install` (creates symlinks for workspace packages)
3. **Turbo starts** → `postStartCommand` runs `turbo run dev --persistent`
4. **Each app starts** → Runs its `dev` script (e.g., `next dev`, `react-scripts start`, `tsx watch`)
5. **Hot reload** → Source edits trigger rebuilds; Turbo passes changes through symlinks
6. **Nginx routes** → Browser requests `/web-app-1/*` → nginx forwards to internal container → response flows back

### Production Build (`pnpm build`)

1. **Turbo orchestrates** → Builds all packages first (`db:generate`, etc.), then apps
2. **Each app builds** → Runs its `build` script (e.g., `next build`, `tsc`)
3. **Outputs go to `dist/`** → Ready for containerization or deployment
4. **Caching** → Turbo caches outputs; subsequent builds are faster

---

## Template Modification Path

When you clone this repo and gut the example projects:

### Step 1: Clean Up
```bash
# Remove example apps (keep structure)
rm -rf apps/web-app-1 apps/server-app-1
mkdir apps/my-app-1 apps/my-app-2

# Remove example packages (keep structure)
rm -rf packages/logger packages/ui
mkdir packages/my-utils
```

### Step 2: Update Configuration Files
- `package.json` (root): Change workspace name
- `docker-compose.yml`: Update `web-app-1` → `my-app-1`, `server-app-1` → `my-app-2`, etc.
- `.env`: New app names, ports, base paths
- `apps/nginx/templates/proxy.conf.template`: New location blocks
- `turbo.json`: Update env var references if you rename

### Step 3: Add Your First App
Use the [add-project-guide.md](add-project-guide.md) to add your apps and packages.

---

## Key Design Principles

1. **Docker-first runtime** — All tooling runs in containers; host needs only Docker
2. **Workspace linking** — PNPM symlinks packages into apps for instant hot reload
3. **Turbo orchestration** — Single `pnpm dev` starts everything; Turbo handles dependencies
4. **Path-based routing** — Nginx routes by URL path, not port; single published gateway
5. **Environment-driven** — `.env` is the source of truth; values flow through all layers
6. **Separation of concerns** — Apps are deployable; packages are reusable; infrastructure is shared

---

## Common Questions

**Q: Where should I put shared code?**
A: In `packages/`. Create a new package, add code, then depend on it from apps.

**Q: How do I add a database-connected app?**
A: Create the app in `apps/my-db-app/`. In `docker-compose.yml`, connect it to both `appnet` and `dbnet`. The app reads `DATABASE_URL` from `.env`.

**Q: Can I run only one app during development?**
A: Yes! `pnpm dev --filter web-app-1` runs only that app's dev script.

**Q: How do I debug an app?**
A: Attach VS Code to the Node.js inspector port from `.env` (e.g., `WEB_APP_1_DEBUG_PORT`). Breakpoints work in source code.

**Q: Where do migrations live?**
A: In `packages/database/prisma/migrations/`. Turbo's `db:migrate` task manages them.

---

## Next Steps

1. **Read [add-project-guide.md](add-project-guide.md)** — Detailed steps for agents to add new apps and packages
2. **Review [.agents/prompt.md](.agents/prompt.md)** — Getting started guide
3. **Check [.agents/agents.md](.agents/agents.md)** — Quick reference for agent constraints
