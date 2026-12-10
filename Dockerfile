ARG NODE_VERSION=22.16.0

FROM node:${NODE_VERSION}-alpine AS base
RUN npm install --global pnpm@9.14.4 turbo@2.7.5
RUN pnpm config set store-dir ~/.pnpm-store
# -----------------------------------------------------------------------------------
# Uncomment the following lines if you want to use a multi-stage build with a locker and pruner
# This is useful for CI builds and avoids the need to install nodeJS on the host.

# FROM base AS locker
# WORKDIR /app
# COPY . .
# RUN --mount=type=cache,id=pnpm,target=~/.pnpm-store pnpm install --prefer-offline

# FROM base AS pruner
# ARG PROJECT
# WORKDIR /app
# COPY --from=locker /app ./
# RUN turbo prune --scope=${PROJECT} --docker
# -----------------------------------------------------------------------------------

FROM base AS pruner
ARG PROJECT
WORKDIR /app
COPY . .
RUN turbo prune --scope=${PROJECT} --docker

FROM base AS builder
ARG PROJECT
ARG WEB_APP_1_BASE_PATH=web-app-1
RUN apk update
RUN apk add --no-cache libc6-compat
WORKDIR /app
# Copy lockfile and package.json's of isolated subworkspace
COPY --from=pruner /app/out/pnpm-lock.yaml ./pnpm-lock.yaml
COPY --from=pruner /app/out/pnpm-workspace.yaml ./pnpm-workspace.yaml
COPY --from=pruner /app/out/json/ .
# First install the dependencies (as they change less often)
RUN --mount=type=cache,id=pnpm,target=~/.pnpm-store pnpm install --frozen-lockfile --prefer-offline
# Copy source code of isolated subworkspace
COPY --from=pruner /app/out/full/ .
RUN PUBLIC_URL="/${WEB_APP_1_BASE_PATH}" turbo build --filter="${PROJECT}"
# remove dev dependencies
RUN --mount=type=cache,id=pnpm,target=~/.pnpm-store pnpm prune --prod --no-optional 
RUN rm -rf ./**/*/src


FROM base AS runner
ARG PROJECT
ENV PROJECT=${PROJECT}
WORKDIR /app
COPY --from=builder --chown=node:node /app .
CMD turbo run ${PROJECT}#start --env-mode=loose

FROM nginx:stable-alpine AS web-runner
ARG WEB_APP_1_BASE_PATH=web-app-1
ENV WEB_APP_1_BASE_PATH=${WEB_APP_1_BASE_PATH}
COPY --from=builder /app/apps/web-app-1/build/ /usr/share/nginx/html/${WEB_APP_1_BASE_PATH}/
COPY apps/web-app-1/nginx.conf.template /etc/nginx/templates/default.conf.template

FROM base AS dev
ARG PROJECT
ENV PROJECT=${PROJECT}
RUN apk update
RUN apk add --no-cache libc6-compat procps
WORKDIR /app
COPY --from=pruner /app/out/pnpm-lock.yaml ./pnpm-lock.yaml
COPY --from=pruner /app/out/pnpm-workspace.yaml ./pnpm-workspace.yaml
COPY --from=pruner /app/out/json/ .
RUN --mount=type=cache,id=pnpm,target=~/.pnpm-store pnpm install --prefer-offline
COPY --from=pruner /app/out/full/ .
WORKDIR /app/apps/${PROJECT}
#CMD npm run dev
#RUN turbo db:generate
#RUN turbo build --filter=${PROJECT}
CMD turbo watch ${PROJECT}#dev --env-mode=loose

FROM base AS workspace
RUN apk update
RUN apk add --no-cache bash docker-cli docker-cli-compose git libc6-compat openssh-client
WORKDIR /app
COPY . .
RUN --mount=type=cache,id=pnpm,target=~/.pnpm-store pnpm install --frozen-lockfile --prefer-offline
CMD ["sh"]
