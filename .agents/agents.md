# Agent Context Reference

This folder contains documentation for AI agents working in a Docker-first monorepo template. Use these files to understand the architecture and add new projects.

## Documentation Index

### 1. **architecture.md** — Multi-Level Design
Start here to understand how the monorepo works at each level:
- **Docker & Compose** (containers, services, networks)
- **Build Orchestration** (Turbo, PNPM workspaces, task definitions)
- **Node.js Structure** (apps, packages, TypeScript config)
- **Routing** (Nginx, path-based gateway, environment variables)

**Use this when:** You need to understand how Docker, Turbo, Node.js, and routing fit together. You're adding a new app and need to know what changes at each level.

### 2. **add-project-guide.md** — Step-by-Step Instructions
Detailed, copy-paste-ready guide for agents to add new apps and packages:
- Part 1: Adding a new app (folder, config, Docker, Nginx, .env)
- Part 2: Adding a new package (reusable code)
- Part 3: Adding config packages (ESLint, Jest, TypeScript)
- Part 4: Database-connected features
- Part 5: App templates (Node.js, React, Next.js)

**Use this when:** You're actively adding a new project. Follow the parts sequentially based on what you need.

### 3. **prompt.md** — Getting Started Guide
Comprehensive introduction to the template:
- What's included and why
- How to customize for your project
- Common development workflows
- Deployment considerations

**Use this when:** You're first cloning the repo, or helping someone onboard.

### 4. **agents.md** (this file) — Quick Reference
This index and agent constraints.

---

## Quick Start for Agents

### I need to add a new app
→ Read [architecture.md](architecture.md) **Level 1–4**, then follow [add-project-guide.md](add-project-guide.md) **Part 1**

### I need to add shared code (a package)
→ Follow [add-project-guide.md](add-project-guide.md) **Part 2**

### I need to connect an app to the database
→ Follow [add-project-guide.md](add-project-guide.md) **Part 4**

### I need to understand why something is structured a certain way
→ Read [architecture.md](architecture.md) for the relevant level

### I'm new to this template
→ Start with [prompt.md](prompt.md)

---

## Core Principles (Agent Constraints)

### ✅ Do This

- **Understand multi-level implications** — Changes often touch Docker, Turbo, Node config, and Nginx simultaneously
- **Use the template patterns** — Reference existing `package.json`, `tsconfig.json`, and Docker Compose entries
- **Edit `.env` when adding projects** — This drives the entire system (Docker, Nginx, Turbo, app startup)
- **Keep `pnpm-workspace.yaml` untouched** — It auto-discovers `apps/*` and `packages/*`
- **Use PNPM workspace dependencies** — Packages are symlinked for hot reload; use `"@workspace/*"` in dependencies
- **Reference Prisma for database** — All database access goes through `packages/database/prisma/schema.prisma`
- **Add Nginx routes for new apps** — Browser access requires a location block in `proxy.conf.template`

### ❌ Don't Do This

- **Hardcode ports** — Always use `.env` variables
- **Bypass Docker** — Don't assume Node/PNPM/Prisma are on the host
- **Mix internal and external URLs** — Use service DNS inside containers (`postgres:5432`), Nginx routes for browsers
- **Skip Turbo updates** — If an app's dev/build scripts change, update `turbo.json` accordingly
- **Forget Docker Compose** — Every new app needs a service entry (even if it's never run in production)
- **Duplicate code between apps** — Put shared logic in `packages/`
- **Create app-specific configs** — Move repeated config to `packages/` (ESLint, TypeScript, Jest presets)

---

## Architecture at a Glance

```
┌─────────────────────────────────────────────────────────────┐
│  Browser (localhost:18080)                                  │
└─────────────────────────────────────────────────────────────┘
                             ↓
┌─────────────────────────────────────────────────────────────┐
│  Nginx Gateway (docker-compose: nginx service)              │
│  • Reads routes from proxy.conf.template                    │
│  • Routes /web-app-1/* → web-app-1:80                       │
│  • Routes /server-app-1/* → server-app-1:3000               │
└─────────────────────────────────────────────────────────────┘
           ↓                          ↓                  ↓
┌──────────────────────┐  ┌──────────────────────┐  ┌──────────────┐
│  web-app-1 Container │  │  server-app-1 Cont.  │  │  Other Apps  │
│  (Turbo dev runs     │  │  (Turbo dev runs     │  │              │
│   pnpm dev/build)    │  │   pnpm dev/build)    │  │              │
└──────────────────────┘  └──────────────────────┘  └──────────────┘
           ↓                          ↓
┌──────────────────────────────────────────────────────────────┐
│  PNPM Workspace (symlinks apps to packages)                  │
│  • packages/database (Prisma schema)                         │
│  • packages/logger (shared code)                             │
│  • packages/ui (shared React components)                     │
│  • packages/typescript-config (shared TS config)             │
└──────────────────────────────────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│  Postgres Container (docker-compose: postgres service)       │
└──────────────────────────────────────────────────────────────┘
```

**Flow:**
1. Browser sends request to `http://localhost:18080/web-app-1/path`
2. Nginx routes to `web-app-1:80/path` (Docker service DNS)
3. web-app-1 container (running Turbo + app dev server) handles the request
4. If needed, app reads database via `DATABASE_URL=postgres:5432` (Docker service DNS)
5. Response flows back through Nginx to browser

---

## Environment Variables: The Control Panel

The `.env` file is the single source of truth. Every layer reads from it:

```env
PORT=18080                           # Published port (browser accesses this)
REPO_HOST=localhost                  # External domain

# Per-app configuration (repeat for each app)
MY_APP_NAME=my-app-container         # Docker container name
MY_APP_PORT=3000                     # Port inside the container
MY_APP_BASE_PATH=/my-app             # Nginx route path
MY_APP_DEBUG_PORT=9231               # Node.js inspector port

# Database (shared)
DATABASE_URL=postgresql://...        # Container-internal Postgres DNS
POSTGRES_DB=app_db
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
```

When you add a new app, you must add these four variables to `.env` and reference them in:
- `docker-compose.yml` (service definition)
- `proxy.conf.template` (nginx routing)
- `turbo.json` (if the app needs env vars in dev mode)

---

## File Map

```
.agents/                          ← Agent context files (you are here)
├── agents.md                     ← This file (index & constraints)
├── architecture.md               ← Multi-level design explanation
├── add-project-guide.md          ← Step-by-step: add apps/packages
├── prompt.md                     ← Getting started & customization

apps/                             ← Deployable applications
├── nginx/                        ← Gateway service (don't remove)
│   └── templates/
│       └── proxy.conf.template   ← Edit to add routes
├── web-app-1/ (or your app)      ← Web frontend
└── server-app-1/ (or your app)   ← API backend

packages/                         ← Shared code
├── database/                     ← Prisma schema & migrations
├── logger/                       ← Shared logging
├── ui/                           ← Shared React components
├── typescript-config/            ← TS presets
├── eslint-config/                ← Linting presets
└── jest-presets/                 ← Test config

docker-compose.yml                ← Define all services & networks
Dockerfile                        ← Multi-stage build (apps run via turbo)
pnpm-workspace.yaml               ← Workspace globs (don't change)
package.json                      ← Root workspace config
turbo.json                        ← Task orchestration (update when adding apps)
.env                              ← Environment variables (create, don't commit)
```

---

## Next Steps

1. Read [architecture.md](architecture.md) to understand the full system
2. Use [add-project-guide.md](add-project-guide.md) to add your first project
3. Refer back to these files when making changes at multiple layers
