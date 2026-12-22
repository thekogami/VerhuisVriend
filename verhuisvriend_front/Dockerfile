# ---- Build ----
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
# Public, build-time values (see .env.example). They end up in the static bundle: never pass secrets.
ARG VITE_API_BASE_URL=""
ARG VITE_MAP_TILE_URL=""
ARG VITE_MAP_ATTRIBUTION=""
ARG VITE_LEGAL_NAME=""
ARG VITE_LEGAL_ADDRESS=""
ARG VITE_LEGAL_EMAIL=""
ARG VITE_LEGAL_KVK=""
ARG VITE_LEGAL_VAT=""
ARG VITE_HOSTING_PROVIDER=""
ENV VITE_API_BASE_URL=$VITE_API_BASE_URL \
    VITE_MAP_TILE_URL=$VITE_MAP_TILE_URL \
    VITE_MAP_ATTRIBUTION=$VITE_MAP_ATTRIBUTION \
    VITE_LEGAL_NAME=$VITE_LEGAL_NAME \
    VITE_LEGAL_ADDRESS=$VITE_LEGAL_ADDRESS \
    VITE_LEGAL_EMAIL=$VITE_LEGAL_EMAIL \
    VITE_LEGAL_KVK=$VITE_LEGAL_KVK \
    VITE_LEGAL_VAT=$VITE_LEGAL_VAT \
    VITE_HOSTING_PROVIDER=$VITE_HOSTING_PROVIDER
RUN npm run build-only

# ---- Serve ----
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
