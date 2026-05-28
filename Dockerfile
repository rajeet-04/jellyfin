# =============================================================================
# Multi-stage Dockerfile: Jellyfin backend + custom web client
# =============================================================================

# Stage 1: Build the custom web client
FROM node:24-alpine AS web-build
WORKDIR /web
COPY jellyfin-web/package*.json ./
RUN npm ci --no-audit
COPY jellyfin-web/ .
RUN npm run build:production

# Stage 2: Build the .NET backend
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS server-build
WORKDIR /src
COPY . .
RUN dotnet publish Jellyfin.Server \
    --configuration Release \
    --output /app \
    --no-self-contained

# Stage 3: Runtime image
FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /jellyfin

# Install runtime dependencies for media processing (optional, add ffmpeg if needed)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*

# Copy the built backend
COPY --from=server-build /app .

# Copy the built web client
COPY --from=web-build /web/dist ./jellyfin-web

# Expose default Jellyfin ports
EXPOSE 8096 8920

# Data volumes
VOLUME ["/config", "/cache", "/media"]

ENV JELLYFIN_DATA_DIR=/config
ENV JELLYFIN_CACHE_DIR=/cache
ENV JELLYFIN_WEB_DIR=/jellyfin/jellyfin-web

ENTRYPOINT ["./jellyfin", \
    "--datadir", "/config", \
    "--cachedir", "/cache"]
