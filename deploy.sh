#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

exec 9>/tmp/star-burger-deploy.lock
if ! flock -n 9; then
    echo "Deploy is already running" >&2
    exit 1
fi

echo "==> Updating code"
git fetch --all --prune
git reset --hard origin/main

mkdir -p media static

echo "==> Building images"
docker compose -f docker-compose.prod.yml --profile build build

echo "==> Copying frontend bundles and Django static"
docker run --rm -v "$PROJECT_DIR/static:/out" star-burger-frontend \
    sh -c "cp -r /app/bundles/. /out/"
docker run --rm -v "$PROJECT_DIR/static:/out" star-burger-web \
    sh -c "cp -r /app/static/. /out/"

echo "==> Applying migrations"
docker compose -f docker-compose.prod.yml run --rm web \
    python manage.py migrate --noinput

echo "==> Starting containers"
docker compose -f docker-compose.prod.yml up -d

echo "==> Sending Rollbar deploy notification"
if grep -q '^ROLLBAR_ACCESS_TOKEN=.' .env 2>/dev/null; then
    ACCESS_TOKEN=$(grep -E '^ROLLBAR_ACCESS_TOKEN=' .env | head -1 | cut -d= -f2- | tr -d "'\"")
    ROLLBAR_ENV=$(grep -E '^ROLLBAR_ENVIRONMENT=' .env | head -1 | cut -d= -f2- | tr -d "'\"" || true)
    ROLLBAR_ENV=${ROLLBAR_ENV:-production}
    COMMIT_HASH=$(git rev-parse HEAD)
    AUTHOR=$(git log -1 --pretty=format:'%an')
    COMMENT=$(git log -1 --pretty=format:'%s')

    curl -sS -X POST https://api.rollbar.com/api/1/deploy/ \
        -H "Content-Type: application/json" \
        -d "{
            \"access_token\": \"$ACCESS_TOKEN\",
            \"environment\": \"$ROLLBAR_ENV\",
            \"revision\": \"$COMMIT_HASH\",
            \"local_username\": \"$AUTHOR\",
            \"comment\": \"$COMMENT\"
        }" || true
else
    echo "ROLLBAR_ACCESS_TOKEN is not set, skipping"
fi

echo "==> Done"
