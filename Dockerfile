# syntax=docker/dockerfile:1

FROM node:24-trixie-slim AS web
WORKDIR /app/web

COPY web/package*.json ./
RUN npm ci

COPY web/ ./
COPY server/src/event-activity-plan.ts server/src/nudges.ts server/src/chore-goal.ts server/src/routine-websites.ts server/src/routine-chores.ts server/src/travel-context.ts server/src/kit-balances.ts server/src/recipe-tag-suggestions.ts /app/server/src/

RUN npm run build

FROM node:24-trixie-slim AS dependencies
WORKDIR /app/server

COPY server/package*.json ./
RUN npm ci --omit=dev

FROM node:24-trixie-slim AS runtime

ENV NODE_ENV=production \
    DATA_DIR=/data \
    PORT=8080

RUN --mount=type=secret,id=host_ca,required=true,mode=0444 \
    sed -i "s|http://deb.debian.org|https://deb.debian.org|g" \
      /etc/apt/sources.list.d/debian.sources \
    && apt-get \
       -o Acquire::ForceIPv4=true \
       -o Acquire::https::CaInfo=/run/secrets/host_ca \
       -o APT::Update::Error-Mode=any update \
    && apt-get \
       -o Acquire::ForceIPv4=true \
       -o Acquire::https::CaInfo=/run/secrets/host_ca \
       install -y --no-install-recommends ca-certificates \
    && apt-get -o Acquire::ForceIPv4=true upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN rm -rf \
    /usr/local/lib/node_modules/npm \
    /usr/local/lib/node_modules/corepack \
    /opt/yarn-* \
    /usr/local/bin/npm \
    /usr/local/bin/npx \
    /usr/local/bin/yarn \
    /usr/local/bin/yarnpkg \
    /usr/local/bin/corepack

WORKDIR /app/server

COPY server/ ./
COPY --from=dependencies /app/server/node_modules ./node_modules
COPY --from=web /app/web/dist /app/web/dist

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN mkdir -p /data \
    && chown node:node /data \
    && command -v setpriv

VOLUME /data

ENTRYPOINT ["docker-entrypoint.sh"]

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:8080/api/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "src/node.ts"]
