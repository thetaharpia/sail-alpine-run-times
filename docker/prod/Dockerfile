# =============================================================================
# Laravel Production (Alpine / PHP-FPM)
#
# Base image for production. Ships php-fpm by default; the app itself
# (source, .env, artisan) is expected to be added by a consumer Dockerfile
# `FROM` this image, or mounted at deploy time.
#
# Toggles (see scripts/build-and-push-prod.sh for the tag matrix):
#   WITH_OCTANE      true/false  octane (swoole) instead of php-fpm as the app server
#   WITH_HORIZON     true/false  adds a supervisor program running `artisan horizon`
#   WITH_PNPM_BUILD  true/false  bundles node + pnpm (skip for API-only images)
#
# Migrations are a runtime decision, not a build one: set RUN_MIGRATIONS=true
# on the container to have start-container run `artisan migrate --force`
# before the app server boots.
# =============================================================================
ARG PHP_VERSION=8.5

FROM node:24-alpine AS node

# =============================================================================
FROM php:${PHP_VERSION}-fpm-alpine

LABEL maintainer="Pedro Viana"

ARG WWWGROUP=1000
ARG POSTGRES_VERSION=17

ARG WITH_OCTANE=false
ARG WITH_HORIZON=false
ARG WITH_PNPM_BUILD=false

WORKDIR /var/www/html

ENV TZ=America/Sao_Paulo

# SUPERVISOR_APP_COMMAND depends on WITH_OCTANE, and ENV can't branch on an ARG,
# so the resolved command is baked into a file that start-container loads as the
# default, letting the container still override SUPERVISOR_APP_COMMAND if set.
RUN if [ "$WITH_OCTANE" = "true" ]; then \
        echo -n "php /var/www/html/artisan octane:start --server=swoole --host=0.0.0.0 --port=80" > /usr/local/etc/default-app-command; \
    else \
        echo -n "php-fpm -F" > /usr/local/etc/default-app-command; \
    fi

# Instalar helper para extensões PHP
ADD --chmod=0755 https://github.com/mlocati/docker-php-extension-installer/releases/latest/download/install-php-extensions /usr/local/bin/

# Timezone
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# Dependências do sistema
RUN apk update && apk upgrade && \
    apk add --no-cache \
    bash \
    curl \
    ca-certificates \
    zip \
    unzip \
    git \
    supervisor \
    libcap \
    tzdata \
    libsodium-dev \
    brotli \
    librsvg \
    ffmpeg

# Extensões PHP (swoole só entra quando WITH_OCTANE=true)
RUN EXT="bcmath bz2 exif excimer gd igbinary intl ldap mbstring memcached opcache pcntl pdo_pgsql pgsql redis sockets uv zip"; \
    if [ "$WITH_OCTANE" = "true" ]; then EXT="$EXT swoole"; fi; \
    install-php-extensions $EXT

# vips fica fora do install-php-extensions: o REST da pecl.php.net vive quebrado
# pra esse pacote ("does not have REST dependency information available"), então
# compilamos direto do tarball abaixo.
ARG VIPS_PECL_VERSION=1.0.13
RUN apk add --no-cache vips \
    && apk add --no-cache --virtual .vips-build-deps $PHPIZE_DEPS vips-dev \
    && docker-php-source extract \
    && curl -fsSL "https://pecl.php.net/get/vips-${VIPS_PECL_VERSION}.tgz" -o /tmp/vips.tgz \
    && mkdir -p /tmp/vips \
    && tar -xzf /tmp/vips.tgz -C /tmp/vips --strip-components=1 \
    && ( cd /tmp/vips && phpize && ./configure && make -j"$(nproc)" && make install ) \
    && docker-php-ext-enable vips \
    && apk del .vips-build-deps \
    && rm -rf /tmp/vips /tmp/vips.tgz \
    && docker-php-source delete \
    && rm -rf /var/cache/apk/* /tmp/* /var/tmp/*

# PostgreSQL Client
RUN apk add --no-cache postgresql${POSTGRES_VERSION}-client || apk add --no-cache postgresql16-client

# Composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Node.js + pnpm (só quando WITH_PNPM_BUILD=true; imagens API-only não precisam)
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN if [ "$WITH_PNPM_BUILD" = "true" ]; then \
        ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
        ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
        npm install -g pnpm; \
    else \
        rm -rf /usr/local/bin/node /usr/local/lib/node_modules; \
    fi

# Capabilities para bind em portas baixas (modo octane)
RUN setcap "cap_net_bind_service=+ep" /usr/local/bin/php

# git safe directory (o app é adicionado por cima desta imagem ou montado em deploy)
RUN git config --system --add safe.directory /var/www/html

# Horizon (queue worker) só quando WITH_HORIZON=true — supervisord.conf inclui
# qualquer *.conf desse diretório, então deixamos vazio quando desligado.
RUN mkdir -p /var/log/supervisor /etc/supervisor/conf.d/conf.d
COPY horizon.conf /tmp/horizon.conf
RUN if [ "$WITH_HORIZON" = "true" ]; then \
        cp /tmp/horizon.conf /etc/supervisor/conf.d/conf.d/horizon.conf; \
    fi \
    && rm -f /tmp/horizon.conf

COPY php.ini /usr/local/etc/php/conf.d/99-custom.ini
COPY start-container /usr/local/bin/start-container
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf
RUN chmod +x /usr/local/bin/start-container

EXPOSE 80/tcp
EXPOSE 9000/tcp

ENTRYPOINT ["start-container"]
