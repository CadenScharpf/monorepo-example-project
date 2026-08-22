# Guide: Adding New Projects (Apps & Packages)

This guide helps agents systematically add new applications and packages to the monorepo template.

## Part 1: Adding a New App

### 1.1 Create the Folder and Basic Config

**Command:**
```bash
mkdir -p apps/my-new-app
cd apps/my-new-app
```

**Create `package.json`:**
```json
{
  "name": "@workspace/my-new-app",
  "version": "0.0.1",
  "private": true,
  "scripts": {
    "dev": "node src/index.js",
    "build": "tsc",
    "test": "jest",
    "lint": "eslint src",
    "clean": "rm -rf dist"
  },
  "dependencies": {},
  "devDependencies": {
    "typescript": "workspace:*"
  }
}
```

**Create `tsconfig.json`:**
```json
{
  "extends": "../../packages/typescript-config/base.json",
  "compilerOptions": {
    "outDir": "./dist",
    "rootDir": "./src"
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}
```

**Create `src/` folder:**
```bash
mkdir -p src
touch src/index.ts
```

### 1.2 Add to Docker Compose

Edit `docker-compose.yml` and add your app service:

```yaml
  my-new-app:
    <<: *default-cfg
    build:
      target: runner
      args: 
        - PROJECT=my-new-app
    container_name: ${MY_NEW_APP_NAME:?err}
    environment:
      - NODE_ENV=production
      - PORT=${MY_NEW_APP_PORT}
    networks: [appnet]
    # Add this line if the app needs database access:
    # networks: [appnet, dbnet]
```

### 1.3 Update `.env`

Add environment variables:

```env
MY_NEW_APP_NAME=my-new-app-container
MY_NEW_APP_PORT=3000
MY_NEW_APP_BASE_PATH=/my-new-app
MY_NEW_APP_DEBUG_PORT=9231
```

### 1.4 Add Nginx Routing

Edit `apps/nginx/templates/proxy.conf.template` and add a location block:

```nginx
location = /${MY_NEW_APP_BASE_PATH} {
    return 301 /${MY_NEW_APP_BASE_PATH}/;
}

location /${MY_NEW_APP_BASE_PATH}/ {
    proxy_pass http://${MY_NEW_APP_UPSTREAM};
    proxy_http_version 1.1;
    proxy_set_header Host              $host;
    proxy_set_header X-Real-IP         $remote_addr;
    proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
    proxy_set_header Upgrade           $http_upgrade;
    proxy_set_header Connection        $connection_upgrade;
}
```

### 1.5 Update Nginx Environment

In `docker-compose.yml`, update the `nginx` service `environment` section:

```yaml
  nginx:
    environment:
      - WEB_APP_1_UPSTREAM=${WEB_APP_1_NAME}:80
      - SERVER_APP_1_UPSTREAM=${SERVER_APP_1_NAME}:80
      - MY_NEW_APP_UPSTREAM=${MY_NEW_APP_NAME}:${MY_NEW_APP_PORT}  # Add this line
```

### 1.6 Update Turbo (if needed)

If your app needs special environment variables in dev mode, update `turbo.json`:

```json
{
  "tasks": {
    "dev": {
      "env": [
        "MY_NEW_APP_PORT",
        "MY_NEW_APP_DEBUG_PORT",
        "DATABASE_URL"  // if it needs the database
      ]
    }
  }
}
```

### 1.7 Test

```bash
# Install dependencies
pnpm install

# Start dev mode
pnpm dev

# Check if the app is accessible
curl http://localhost:18080/my-new-app/
```

---

## Part 2: Adding a New Package

### 2.1 Create the Folder and Basic Config

**Command:**
```bash
mkdir -p packages/my-utils
cd packages/my-utils
```

**Create `package.json`:**
```json
{
  "name": "@workspace/my-utils",
  "version": "0.0.1",
  "private": true,
  "main": "./dist/index.js",
  "types": "./dist/index.d.ts",
  "scripts": {
    "build": "tsc",
    "test": "jest",
    "lint": "eslint src",
    "clean": "rm -rf dist"
  },
  "dependencies": {},
  "devDependencies": {
    "typescript": "workspace:*"
  }
}
```

**Create `tsconfig.json`:**
```json
{
  "extends": "../../packages/typescript-config/base.json",
  "compilerOptions": {
    "outDir": "./dist",
    "rootDir": "./src",
    "declaration": true
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}
```

**Create source structure:**
```bash
mkdir -p src/__tests__
touch src/index.ts
touch src/__tests__/index.test.ts
```

### 2.2 Make Apps Depend on It

In any app's `package.json`, add the package as a dependency:

```json
{
  "dependencies": {
    "@workspace/my-utils": "*"
  }
}
```

Then run:
```bash
pnpm install
```

PNPM will automatically create a symlink from the app's `node_modules/@workspace/my-utils` to `packages/my-utils`. Changes to the package are immediately visible in the app.

### 2.3 Test

```bash
# From app that depends on my-utils
import { myFunction } from "@workspace/my-utils";

// Hot reload works — edit packages/my-utils/src/index.ts and the app updates
```

---

## Part 3: Adding a Shared Config Package

For config that multiple apps share (e.g., ESLint, Jest, TypeScript):

### 3.1 Create the Package

```bash
mkdir -p packages/my-config
cd packages/my-config
```

**`package.json`:**
```json
{
  "name": "@workspace/my-config",
  "version": "0.0.1",
  "private": true,
  "main": "./index.js"
}
```

### 3.2 Add Config Files

Example for ESLint:
```bash
touch index.js
```

**`index.js`:**
```javascript
module.exports = {
  extends: ["eslint:recommended"],
  parserOptions: {
    ecmaVersion: 2022,
  },
};
```

### 3.3 Reference in Apps

In an app's `.eslintrc.js`:
```javascript
module.exports = {
  extends: ["@workspace/my-config"],
};
```

---

## Part 4: Adding Database-Connected Features

If your app needs the database:

### 4.1 Update Docker Compose

In `docker-compose.yml`, add `dbnet` to the app's networks:

```yaml
  my-db-app:
    networks: [appnet, dbnet]  # Both networks
```

### 4.2 Add Database Schema

Edit `packages/database/prisma/schema.prisma` and add your models:

```prisma
model MyEntity {
  id      Int     @id @default(autoincrement())
  name    String
  createdAt DateTime @default(now())
}
```

### 4.3 Create and Run Migration

```bash
pnpm db:migrate dev --name "add_my_entity"
```

This:
1. Creates a migration in `packages/database/prisma/migrations/`
2. Runs it against your dev database
3. Generates the Prisma client

### 4.4 Use in Your App

In your app, import Prisma:

```typescript
import { PrismaClient } from "@workspace/database";

const prisma = new PrismaClient();
const entities = await prisma.myEntity.findMany();
```

---

## Part 5: Typical App Templates

### Node.js API (Express/Fastify)

```typescript
// apps/my-api/src/index.ts
import express from "express";
const app = express();
const PORT = process.env.PORT || 3000;

app.get("/health", (req, res) => {
  res.json({ status: "ok" });
});

app.listen(PORT, () => {
  console.log(`API running on port ${PORT}`);
});
```

**`.env` values:**
```env
MY_API_PORT=3000
MY_API_BASE_PATH=/my-api
```

### React Web App

```bash
# Option 1: Create React App
cd apps
npx create-react-app my-web-app --template typescript

# Option 2: Vite
cd apps
npm create vite@latest my-web-app -- --template react-ts
```

**`.env` values:**
```env
MY_WEB_APP_PORT=3000
MY_WEB_APP_BASE_PATH=/my-web-app
PUBLIC_URL=/my-web-app/
VITE_PUBLIC_URL=/my-web-app/
```

### Next.js App

```bash
cd apps
npx create-next-app@latest my-next-app --typescript
```

**Update `next.config.js`:**
```javascript
const nextConfig = {
  basePath: process.env.NEXT_PUBLIC_BASE_PATH || "/my-next-app",
};
module.exports = nextConfig;
```

**`.env` values:**
```env
MY_NEXT_APP_PORT=3000
MY_NEXT_APP_BASE_PATH=/my-next-app
NEXT_PUBLIC_BASE_PATH=/my-next-app
```

---

## Common Patterns

### Sharing Code Between Apps

1. Create a package: `packages/my-shared-logic/`
2. Both apps depend on it: Add `"@workspace/my-shared-logic": "*"` to their `package.json`
3. PNPM symlinks it; hot reload works automatically

### API Communication

Apps can call each other via Nginx:

```typescript
// In web-app calling server-app
const response = await fetch("/server-app-1/api/data");
```

Or via Docker service DNS (container-to-container):

```typescript
// In one container calling another
const response = await fetch("http://my-other-app:3000/api/data");
```

### Secrets & Credentials

Store in `.env`, never commit it:

```env
DATABASE_URL=...
API_KEY=secret123
```

Reference in code:
```typescript
const apiKey = process.env.API_KEY;
```

---

## Troubleshooting

**Q: "Cannot find module '@workspace/my-utils'"**
A: Run `pnpm install` in the root. PNPM may not have created the symlink yet.

**Q: App not accessible at `/my-app/`**
A: Check:
1. `.env` has `MY_APP_NAME` and `MY_APP_BASE_PATH`
2. `docker-compose.yml` has the service and environment vars
3. `proxy.conf.template` has the location block
4. Run `docker compose restart nginx`

**Q: Hot reload not working**
A: Ensure:
1. `pnpm dev` is running (check `pnpm dev` output)
2. Source files are edited inside the container (VS Code devcontainer)
3. The app's `dev` script watches for changes (e.g., `--watch`, `--mode development`)

**Q: Database migrations not running**
A: Check:
1. `packages/database/prisma/migrations/` exists and has migration files
2. `DATABASE_URL` in `.env` is correct and postgres is running
3. Run `pnpm db:migrate dev` to verify manually

---

## Next Steps

1. Choose an app template (Node.js, React, Next.js, etc.)
2. Follow Part 1 to add it to the monorepo
3. For database-connected apps, follow Part 4
4. Run `pnpm install` and `pnpm dev` to test
5. Access your app at `http://localhost:18080/my-app/` (or your configured `PORT` and base path)
