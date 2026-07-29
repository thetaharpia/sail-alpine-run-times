#!/usr/bin/env bash
#
# Builds and pushes the production (php-fpm) tag matrix to Docker Hub.
#
# Tag scheme (per PHP version, e.g. 8.5):
#   8.5-prod                          fpm,   no horizon, no pnpm
#   8.5-prod-octane                   octane instead of fpm
#   8.5-prod-horizon                  + horizon worker
#   8.5-prod-pnpm                     + node/pnpm toolchain
#   8.5-prod-octane-horizon
#   8.5-prod-octane-pnpm
#   8.5-prod-horizon-pnpm
#   8.5-prod-octane-horizon-pnpm
#
# Migrations are NOT part of the tag matrix: set RUN_MIGRATIONS=true on the
# container at deploy time to run `artisan migrate --force` before boot.
#
# Usage:
#   REPO=pedrovian4/laravel-prod-alpine ./scripts/build-and-push-prod.sh
#   PLATFORMS=linux/amd64 ./scripts/build-and-push-prod.sh   # single-arch, faster local test
#   DRY_RUN=1 ./scripts/build-and-push-prod.sh                # print the matrix, build nothing

set -euo pipefail

REPO="${REPO:-pedrovian4/laravel-prod-alpine}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"
PHP_VERSIONS="${PHP_VERSIONS:-8.4 8.5}"
DRY_RUN="${DRY_RUN:-0}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
context="$ROOT_DIR/docker/prod"

if [ ! -f "$context/Dockerfile" ]; then
    echo "missing: $context/Dockerfile" >&2
    exit 1
fi

for version in $PHP_VERSIONS; do
    for with_octane in false true; do
        for with_horizon in false true; do
            for with_pnpm in false true; do
                tag="$version-prod"
                [ "$with_octane" = "true" ] && tag="$tag-octane"
                [ "$with_horizon" = "true" ] && tag="$tag-horizon"
                [ "$with_pnpm" = "true" ] && tag="$tag-pnpm"

                echo "=== $REPO:$tag (WITH_OCTANE=$with_octane WITH_HORIZON=$with_horizon WITH_PNPM_BUILD=$with_pnpm) ==="

                if [ "$DRY_RUN" = "1" ]; then
                    continue
                fi

                docker buildx build \
                    --platform "$PLATFORMS" \
                    --build-arg "PHP_VERSION=$version" \
                    --build-arg "WITH_OCTANE=$with_octane" \
                    --build-arg "WITH_HORIZON=$with_horizon" \
                    --build-arg "WITH_PNPM_BUILD=$with_pnpm" \
                    -t "$REPO:$tag" \
                    --push \
                    "$context"
            done
        done
    done
done
