# Pathly in a container. Build and run with docker compose (see README).

# ---- web UI
FROM node:24-slim AS web
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@12.3.4 --activate
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY index.html vite.config.ts tsconfig.json ./
COPY src/ src/
RUN pnpm build

# ---- runtime deps only (tsx runs the TypeScript server directly)
FROM node:24-slim AS deps
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@12.3.4 --activate
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile --prod

# ---- app
FROM node:24-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
# UID 1000 (taken from the base image's `node` user) matches the usual first user on a Linux host,
# so the ./data bind mount stays writable. Docker Desktop (macOS/Windows) maps ownership itself.
RUN userdel --remove node && useradd --uid 1000 --create-home --shell /bin/bash pathly
WORKDIR /app
# Volumes mount over these (data: your database, same folder as a native run; .claude: login)
RUN mkdir -p data /home/pathly/.claude && chown -R pathly:pathly data /home/pathly

USER pathly
# Claude Code is the default AI provider. Log in once with `claude auth login` inside the container
# (kept in the claude volume), or pass CLAUDE_CODE_OAUTH_TOKEN.
# "stable", "latest" or an exact version. Installed before the app is copied, so code changes
# don't download it again; to pick up a newer release, rebuild with --no-cache or pass
# --build-arg CLAUDE_CODE_VERSION=<version>.
ARG CLAUDE_CODE_VERSION=stable
RUN curl -fsSL https://claude.ai/install.sh | bash -s "$CLAUDE_CODE_VERSION" && rm -rf /home/pathly/.claude/*
ENV PATH="/home/pathly/.local/bin:/app/node_modules/.bin:$PATH" \
    CLAUDE_CONFIG_DIR=/home/pathly/.claude \
    DISABLE_AUTOUPDATER=1 \
    NODE_ENV=production PATHLY_HOST=0.0.0.0 PORT=8787

# App files stay root-owned: the app only writes to data/.
COPY --from=deps /app/node_modules node_modules
COPY package.json ./
COPY server/ server/
COPY src/shared/ src/shared/
COPY scripts/ scripts/
COPY docker/entrypoint.sh /usr/local/bin/
COPY --from=web /app/dist dist

EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s \
    CMD curl -fs http://127.0.0.1:${PORT}/api/health >/dev/null || exit 1
ENTRYPOINT ["entrypoint.sh"]
CMD ["tsx", "server/index.ts"]
