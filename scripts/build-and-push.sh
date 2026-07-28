#!/usr/bin/env bash
#
# Builds and pushes the full sail-alpine tag matrix to Docker Hub.
#
# Tag scheme (per PHP version, e.g. 8.5):
#   8.5                              octane on,  no browser drivers
#   8.5-no-octane                    octane off, no browser drivers
#   8.5-chrome                       octane on,  + chromedriver
#   8.5-gecko                        octane on,  + geckodriver
#   8.5-chrome-gecko                 octane on,  + both drivers
#   8.5-no-octane-chrome             octane off, + chromedriver
#   8.5-no-octane-gecko              octane off, + geckodriver
#   8.5-no-octane-chrome-gecko       octane off, + both drivers
#
# `latest` is aliased to the default 8.5 tag (octane on, no drivers).
#
# Usage:
#   REPO=pedrovian4/laravel-sail-alpine ./scripts/build-and-push.sh
#   PLATFORMS=linux/amd64 ./scripts/build-and-push.sh   # single-arch, faster local test
#   DRY_RUN=1 ./scripts/build-and-push.sh                # print the matrix, build nothing

set -euo pipefail

REPO="${REPO:-pedrovian4/laravel-sail-alpine}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"
PHP_VERSIONS="${PHP_VERSIONS:-8.4 8.5}"
DRY_RUN="${DRY_RUN:-0}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

for version in $PHP_VERSIONS; do
    context="$ROOT_DIR/docker/$version"

    if [ ! -f "$context/Dockerfile" ]; then
        echo "skip: $context/Dockerfile not found" >&2
        continue
    fi

    for with_octane in true false; do
        for with_chrome in false true; do
            for with_gecko in false true; do
                tag="$version"
                [ "$with_octane" = "false" ] && tag="$tag-no-octane"
                [ "$with_chrome" = "true" ] && tag="$tag-chrome"
                [ "$with_gecko" = "true" ] && tag="$tag-gecko"

                extra_tags=()
                if [ "$version" = "8.5" ] && [ "$with_octane" = "true" ] && [ "$with_chrome" = "false" ] && [ "$with_gecko" = "false" ]; then
                    extra_tags+=("-t" "$REPO:latest")
                fi

                echo "=== $REPO:$tag (WITH_OCTANE=$with_octane WITH_CHROMEDRIVER=$with_chrome WITH_GECKODRIVER=$with_gecko) ==="

                if [ "$DRY_RUN" = "1" ]; then
                    continue
                fi

                docker buildx build \
                    --platform "$PLATFORMS" \
                    --build-arg "WITH_OCTANE=$with_octane" \
                    --build-arg "WITH_CHROMEDRIVER=$with_chrome" \
                    --build-arg "WITH_GECKODRIVER=$with_gecko" \
                    -t "$REPO:$tag" \
                    "${extra_tags[@]}" \
                    --push \
                    "$context"
            done
        done
    done
done
