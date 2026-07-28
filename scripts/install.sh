#!/usr/bin/env bash
#
# Installs sail-alpine into a Laravel project.
#
# Usage (from the project root, i.e. where `artisan` lives):
#
#   curl -fsSL https://raw.githubusercontent.com/thetaharpia/sail-alpine-run-times/main/scripts/install.sh | bash -s -- [options]
#
# or, from a local checkout of this repo:
#
#   /path/to/sail-alpine-run-times/scripts/install.sh [options]
#
# Options:
#   --php=8.4|8.5        PHP/runtime variant to install (default: 8.5, Swoole)
#   --octane             Run via Octane (default)
#   --no-octane          Run via artisan serve / plain php server instead of Octane
#   --chrome             Install chromium + chromedriver (Dusk/Pest browser tests)
#   --gecko              Install firefox-esr + geckodriver (Dusk/Pest browser tests)
#   --ref=<git-ref>       Branch/tag/commit to fetch from when downloading over the
#                         network (default: main)
#   --force               Overwrite an existing ./docker/<php> directory
#   -h, --help             Show this help
#
# The script copies docker/<php>/* and docker/pgsql/* into the current project,
# and writes a compose.yaml if none exists yet. If compose.yaml already exists,
# it leaves it untouched and prints the snippet to paste in by hand.

set -euo pipefail

REPO_SLUG="thetaharpia/sail-alpine-run-times"
REF="main"
PHP_VERSION="8.5"
WITH_OCTANE="true"
WITH_CHROMEDRIVER="false"
WITH_GECKODRIVER="false"
FORCE="false"

usage() {
    sed -n '2,26p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

for arg in "$@"; do
    case "$arg" in
        --php=*) PHP_VERSION="${arg#*=}" ;;
        --octane) WITH_OCTANE="true" ;;
        --no-octane) WITH_OCTANE="false" ;;
        --chrome) WITH_CHROMEDRIVER="true" ;;
        --gecko) WITH_GECKODRIVER="true" ;;
        --ref=*) REF="${arg#*=}" ;;
        --force) FORCE="true" ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; usage; exit 1 ;;
    esac
done

if [ "$PHP_VERSION" != "8.4" ] && [ "$PHP_VERSION" != "8.5" ]; then
    echo "error: --php must be 8.4 or 8.5 (got: $PHP_VERSION)" >&2
    exit 1
fi

if [ ! -f "artisan" ]; then
    echo "error: no ./artisan found. Run this from your Laravel project root." >&2
    exit 1
fi

if [ -d "docker/$PHP_VERSION" ] && [ "$FORCE" != "true" ]; then
    echo "error: ./docker/$PHP_VERSION already exists. Re-run with --force to overwrite." >&2
    exit 1
fi

# If the script is running from a local checkout of this repo, copy files
# directly instead of hitting the network.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCAL_REPO_ROOT=""
if [ -f "$SCRIPT_DIR/../docker/$PHP_VERSION/Dockerfile" ]; then
    LOCAL_REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
fi

fetch_file() {
    local rel_path="$1"
    local dest="$2"
    mkdir -p "$(dirname "$dest")"
    if [ -n "$LOCAL_REPO_ROOT" ]; then
        cp "$LOCAL_REPO_ROOT/$rel_path" "$dest"
    else
        curl -fsSL "https://raw.githubusercontent.com/$REPO_SLUG/$REF/$rel_path" -o "$dest"
    fi
}

echo "Installing sail-alpine (php $PHP_VERSION, octane=$WITH_OCTANE, chrome=$WITH_CHROMEDRIVER, gecko=$WITH_GECKODRIVER)"

for f in Dockerfile php.ini start-container supervisord.conf; do
    fetch_file "docker/$PHP_VERSION/$f" "docker/$PHP_VERSION/$f"
done
chmod +x "docker/$PHP_VERSION/start-container"

mkdir -p docker/pgsql
for f in create-testing-database.sql init.sql; do
    fetch_file "docker/pgsql/$f" "docker/pgsql/$f" 2>/dev/null || true
done

BUILD_SNIPPET="  laravel.test:
    build:
      context: ./docker/$PHP_VERSION
      dockerfile: Dockerfile
      args:
        WWWGROUP: '\${WWWGROUP}'
        WITH_OCTANE: '$WITH_OCTANE'
        WITH_CHROMEDRIVER: '$WITH_CHROMEDRIVER'
        WITH_GECKODRIVER: '$WITH_GECKODRIVER'
    image: 'sail-alpine-$PHP_VERSION/app'
    extra_hosts:
      - 'host.docker.internal:host-gateway'
    ports:
      - '\${APP_PORT:-80}:80'
      - '\${VITE_PORT:-5173}:\${VITE_PORT:-5173}'
    environment:
      WWWUSER: '\${WWWUSER}'
      LARAVEL_SAIL: 1
      XDEBUG_MODE: '\${SAIL_XDEBUG_MODE:-off}'
      XDEBUG_CONFIG: '\${SAIL_XDEBUG_CONFIG:-client_host=host.docker.internal}'
    volumes:
      - '.:/var/www/html'
    networks:
      - sail
    depends_on:
      - pgsql
      - redis"

if [ -f compose.yaml ] || [ -f docker-compose.yml ]; then
    echo
    echo "compose.yaml (or docker-compose.yml) already exists, leaving it untouched."
    echo "Paste/adjust this into your laravel.test service:"
    echo
    echo "$BUILD_SNIPPET"
else
    cat > compose.yaml <<EOF
services:
$BUILD_SNIPPET
  pgsql:
    image: 'postgres:18-alpine'
    ports:
      - '\${FORWARD_DB_PORT:-5432}:5432'
    environment:
      PGPASSWORD: '\${DB_PASSWORD:-secret}'
      POSTGRES_DB: '\${DB_DATABASE}'
      POSTGRES_USER: '\${DB_USERNAME}'
      POSTGRES_PASSWORD: '\${DB_PASSWORD:-secret}'
    volumes:
      - 'sail-pgsql:/var/lib/postgresql'
      - './docker/pgsql/create-testing-database.sql:/docker-entrypoint-initdb.d/10-create-testing-database.sql'
    networks:
      - sail
    healthcheck:
      test: ['CMD', 'pg_isready', '-q', '-d', '\${DB_DATABASE}', '-U', '\${DB_USERNAME}']
      retries: 3
      timeout: 5s
  redis:
    image: 'redis:alpine'
    ports:
      - '\${FORWARD_REDIS_PORT:-6379}:6379'
    volumes:
      - 'sail-redis:/data'
    networks:
      - sail
    healthcheck:
      test: ['CMD', 'redis-cli', 'ping']
      retries: 3
      timeout: 5s
networks:
  sail:
    driver: bridge
volumes:
  sail-pgsql:
    driver: local
  sail-redis:
    driver: local
EOF
    echo
    echo "Wrote compose.yaml"
fi

echo
echo "Done. Next steps:"
if [ "$WITH_OCTANE" = "true" ]; then
    echo "  - composer require laravel/octane"
    if [ "$PHP_VERSION" = "8.5" ]; then
        echo "  - php artisan octane:install --server=swoole"
    else
        echo "  - php artisan octane:install --server=frankenphp"
    fi
fi
echo "  - WWWGROUP=\$(id -g) WWWUSER=\$(id -u) docker compose up -d"
