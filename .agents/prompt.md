# Monorepo Starter Framework

This is a **Docker-first monorepo template** designed for rapid project initialization. It provides a complete development environment with containerized workspaces, shared packages, and a clear app/package separation.

## What's Included

- **Monorepo structure** with apps and packages using PNPM workspaces
- **Docker Compose** for local development (PostgreSQL, nginx gateway)
- **DevContainer setup** for VS Code (all tools run in containers)
- **Turbo** for task orchestration (build, dev, test, lint)
- **TypeScript** configured across the stack
- **Example apps**: React web app + Node.js API + nginx gateway
- **Shared packages**: Database (Prisma), logger, UI components, config presets

See [agents.md](agents.md) for comprehensive agent context about the monorepo structure and philosophy.

---

## Getting Started With This Template

### 1. Clone and Rename

```bash
git clone <this-repo-url> my-new-project
cd my-new-project
```

### 2. Customize for Your Project

**Update these files:**

- **`package.json`** (root): Change `"name"` from `monorepo-example-project` to your project name
- **`.devcontainer/devcontainer.json`**: Update `"name"` to your project name
- **`docker-compose.yml`**: 
  - Rename service `workspace` if desired
  - Update container names and labels
  - Adjust `DATABASE_URL` if you change `postgres` service name
- **`.env`**: Create this file from `.env.example` (if available) or set:
  ```env
  REPO_HOST=localhost
  PORT=18080
  WEB_APP_1_PORT=80
  WEB_APP_1_BASE_PATH=web-app-1
  SERVER_APP_1_PORT=3000
  SERVER_APP_1_BASE_PATH=server-app-1
  WEB_APP_1_DEBUG_PORT=9229
  SERVER_APP_1_DEBUG_PORT=9230
  DATABASE_URL=postgresql://postgres:postgres@postgres:5432/app_db
  ```

### 3. Customize App and Package Names

Replace example names throughout the workspace:

- **Rename apps** (inside `apps/`):
  - Rename `web-app-1/` → `your-web-app-name/`
  - Rename `server-app-1/` → `your-server-app-name/`
  - Update `package.json` files inside each app
  - Update references in `docker-compose.yml` and `apps/nginx/templates/proxy.conf.template`

- **Update packages** (inside `packages/`):
  - Keep only packages you need
  - Update `package.json` scope names (e.g., `@your-org/database`)
  - Delete unused packages

### 4. Update Workspace Configuration

- **`pnpm-workspace.yaml`**: Already configured to pick up `apps/*` and `packages/*`, no changes needed unless you change folder structure
- **`turbo.json`**: Update task definitions if you add/remove apps or change naming

### 5. Populate Database Schema

- Edit `packages/database/prisma/schema.prisma` to match your data model
- See the Prisma section below

### 6. Start Development

```bash
# Open in VS Code (devcontainer will initialize automatically)
code .

# Or manually start devcontainer, then in the container terminal:
pnpm dev       # Starts all apps in watch mode via Turbo
pnpm build     # Build all apps and packages
pnpm test      # Run all tests
```

---

## Key Files and Folders

### Root Workspace
- `package.json` — Root workspace manifest (scripts, dependencies for tooling)
- `pnpm-workspace.yaml` — PNPM workspace configuration
- `turbo.json` — Turbo task definitions (build, dev, test, lint)
- `docker-compose.yml` — Services: workspace, postgres, nginx
- `.devcontainer/` — VS Code dev container setup
- `.env` — Environment variables (create this, don't commit)

### Apps (`apps/`)
- `web-app-1/` — React web interface (rename as needed)
- `server-app-1/` — Node.js/TypeScript API (rename as needed)
- `nginx/` — Internal gateway for path-based routing

### Packages (`packages/`)
- `database/` — Prisma schema and migrations (DB access layer)
- `logger/` — Shared logging utility
- `ui/` — Reusable React components
- `typescript-config/` — TypeScript config presets
- `eslint-config/` — Linting rules
- `jest-presets/` — Test configuration

### Docs and Config
- `docs/` — Project documentation
- `.agents/` — Agent context and customization files (agents.md)

---

## Primary Commands

Run these inside the container terminal (via VS Code devcontainer):

```bash
pnpm dev              # Start Turbo dev mode (hot reload for all apps)
pnpm build            # Build all apps and packages
pnpm test             # Run tests
pnpm lint             # Run linters
pnpm format           # Format code with Prettier

# Workspace-specific
pnpm install          # Install dependencies
pnpm clean            # Clean all build outputs

# Database
pnpm db:migrate       # Run Prisma migrations
pnpm db:reset         # Reset database (dev only)
pnpm db:studio        # Open Prisma Studio (GUI)
```

---

## Architecture Highlights

### Docker-First Philosophy

- **Everything runs in containers** — no need to install Node, PNPM, Prisma, or Turborepo on your host
- **DevContainer as primary interface** — VS Code connects to the container; all terminals run inside
- **Production mirrors development** — same Docker Compose structure for both environments

### App vs. Package Boundary

- **Apps** (`apps/`) are deployable services (web frontend, API server)
- **Packages** (`packages/`) provide shared code (database access, UI components, logging)
- **Hot reload works across boundaries** — edits to packages automatically refresh apps in dev mode

### Networking Model

- **Internal (container-to-container):** Use Docker service names (e.g., `postgres:5432`, `server-app-1:3000`)
- **External (browser-facing):** Use nginx gateway with path-based routing (e.g., `/web-app-1`, `/server-app-1`)
- **Single published port:** nginx listens on `PORT` (default 18080 locally); all apps accessed through it

### Database

- Prisma schema in `packages/database/prisma/schema.prisma`
- Migrations live in `packages/database/prisma/migrations/`
- Database URL uses container DNS: `postgresql://postgres:postgres@postgres:5432/app_db`

---

## Common Customizations

### Add a New App

Follow [add-project-guide.md](add-project-guide.md) **Part 1** for complete step-by-step instructions.

### Add a New Package

Follow [add-project-guide.md](add-project-guide.md) **Part 2** for complete step-by-step instructions.

### Change the Database

1. Edit `packages/database/prisma/schema.prisma`
2. Run `pnpm db:migrate dev --name "describe_your_change"`
3. The migration will run automatically on container start (via `postCreateCommand`)

### Modify App Routing

Edit `apps/nginx/templates/proxy.conf.template` to add/change routes. Environment variables like `${WEB_APP_1_BASE_PATH}` are substituted at runtime.

---

## Development Workflow

### Starting Up

1. Open the project in VS Code
2. DevContainer activates automatically (or use "Reopen in Container")
3. `postCreateCommand` installs dependencies
4. `postStartCommand` runs `pnpm dev` to start Turbo watchers
5. Access apps via `http://localhost:18080/web-app-1`, etc.

### Making Changes

- **Edit app code** → Hot reload happens automatically (Turbo watches)
- **Edit shared package code** → All apps using that package see the change immediately
- **Edit database schema** → Create a migration: `pnpm db:migrate dev --name "my_change"`
- **Edit environment config** → Restart services if needed (changes to `.env` may require container restart)

### Debugging

- VS Code debugger is pre-configured to attach to Node.js services
- Use compound launch `Debug: Web + Server` to debug multiple services at once
- Inspect ports come from `.env` (`WEB_APP_1_DEBUG_PORT`, `SERVER_APP_1_DEBUG_PORT`)

### Testing

```bash
pnpm test                    # Run all tests
pnpm test --filter web-app-1 # Run tests for one app
pnpm test -- --watch         # Run in watch mode
```

---

## Deployment

### Build for Production

```bash
pnpm build
```

This builds all apps and packages using Turbo's cache. The result is ready for containerization.

### Container Strategy

Each app typically gets its own `Dockerfile`:
- Base image: `node:20-alpine` or similar
- Copy built artifacts from `pnpm build`
- Expose the app's PORT
- Run the app (e.g., `node dist/index.js` for API, `npm start` for web)

### Database Migrations

- Run migrations in a separate init container or during app startup
- Use `DATABASE_URL` pointing to your production database
- Prisma can auto-migrate on startup if configured

---

## Next Steps

1. **Understand the architecture** — Read [architecture.md](architecture.md)
2. **Add your first project** — Use [add-project-guide.md](add-project-guide.md)
3. **Read the agent reference** — See [agents.md](agents.md) for quick constraints

---

## Troubleshooting

### Container won't start
- Check that Docker Desktop/daemon is running
- Ensure no port conflicts (PORT, 5432, debug ports)
- Run `docker compose logs` to see error details

### Dependencies not installing
- Make sure you're running commands inside the container (via VS Code terminal)
- If PNPM cache is corrupted, delete `node_modules` and `pnpm-lock.yaml`, then `pnpm install`

### Hot reload not working
- Confirm the dev server is running (`pnpm dev` in container terminal)
- Check that source files are mounted (they should be via `.devcontainer/devcontainer.json`)
- Verify file changes are being saved to disk

### Database connection errors
- Check `DATABASE_URL` in `.env` matches the Compose service name (usually `postgres:5432`)
- Run `docker compose ps` to confirm postgres is running
- Run `docker compose logs postgres` to see database logs

---

## License

This is a starter template. Use it as the foundation for your project and customize as needed.
