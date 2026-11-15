# syntax=docker/dockerfile:1.7
#
# Production image for the Dayflow API (and the background worker, which runs
# from the same image with a different command). Build from the repo root —
# npm workspaces need the root lockfile:
#
#   docker build -f apps/api/Dockerfile -t dayflow-api .
#
# The same image serves three roles:
#   api      node apps/api/dist/main.js            (default CMD)
#   worker   npm run worker -w @dayflow/api
#   migrate  node apps/api/dist-scripts/migrate.js (one-shot, before rollout)

ARG NODE_VERSION=22

# ---- build: full install (dev deps for tsc), compile app + migrate script ----
FROM node:${NODE_VERSION}-bookworm-slim AS build
WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/api/package.json apps/api/
COPY packages/contracts/package.json packages/contracts/
RUN npm ci --workspace @dayflow/api --include-workspace-root --no-audit --no-fund

COPY apps/api apps/api
RUN npm run build -w @dayflow/api \
 # migrate.ts is normally run with tsx (a dev dependency); compile it so the
 # runtime image can migrate without dev deps. dist-scripts/ sits next to
 # drizzle/, which is where migrate.ts looks for the migration files.
 && npx -w @dayflow/api tsc scripts/migrate.ts --outDir dist-scripts \
      --module commonjs --target ES2022 --moduleResolution node \
      --esModuleInterop --skipLibCheck --types node

# ---- runtime: production deps only, non-root ----
FROM node:${NODE_VERSION}-bookworm-slim AS runtime
ENV NODE_ENV=production \
    PORT=4000 \
    UPLOAD_DIR=/data/uploads \
    NPM_CONFIG_UPDATE_NOTIFIER=false
WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/api/package.json apps/api/
COPY packages/contracts/package.json packages/contracts/
RUN npm ci --omit=dev --workspace @dayflow/api --include-workspace-root --no-audit --no-fund \
 && npm cache clean --force

COPY --from=build /app/apps/api/dist apps/api/dist
COPY --from=build /app/apps/api/dist-scripts apps/api/dist-scripts
COPY apps/api/drizzle apps/api/drizzle
# Built-in solution packs (board templates included), read at runtime.
COPY apps/api/packs apps/api/packs
COPY apps/api/scripts/backup.mjs apps/api/scripts/backup.mjs

# Local-disk uploads (STORAGE_DRIVER=local) need a writable, mountable path;
# with STORAGE_DRIVER=s3 it simply stays empty.
RUN mkdir -p /data/uploads && chown -R node:node /data
VOLUME ["/data/uploads"]

USER node
EXPOSE 4000

# Liveness only (no database round-trip): a Postgres blip should take the
# instance out of rotation via /readyz, not get the container restarted.
HEALTHCHECK --interval=15s --timeout=5s --start-period=30s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:'+(process.env.PORT||4000)+'/healthz').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]

# Exec form, node as the direct child: SIGTERM reaches Nest's shutdown hooks
# (npm would not forward it reliably). Run with `--init`/`init: true` so a
# real init reaps zombies.
STOPSIGNAL SIGTERM
CMD ["node", "apps/api/dist/main.js"]
