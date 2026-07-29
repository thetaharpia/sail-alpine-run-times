# =============================================================================
# Laravel Sail - Alpine (PHP 8.5 / Swoole)
# =============================================================================
FROM node:24-alpine AS node

# =============================================================================
FROM php:8.5-cli-alpine

LABEL maintainer="Pedro Viana"

ARG WWWGROUP=1000
ARG POSTGRES_VERSION=17

# Toggles used to build the tag matrix (see scripts/build-and-push.sh)
ARG WITH_OCTANE=true
ARG WITH_CHROMEDRIVER=false
ARG WITH_GECKODRIVER=false

WORKDIR /var/www/html

ENV TZ=America/Sao_Paulo
ENV SUPERVISOR_PHP_USER="sail"
ENV PYTHONWARNINGS="ignore::UserWarning:supervisor.options"

# SUPERVISOR_PHP_COMMAND depends on WITH_OCTANE, and ENV can't branch on an ARG,
# so the resolved command is baked into a file that start-container loads as the
# default, letting docker-compose still override SUPERVISOR_PHP_COMMAND if set.
RUN if [ "$WITH_OCTANE" = "true" ]; then \
        echo -n "/usr/local/bin/php -d variables_order=EGPCS /var/www/html/artisan octane:start --server=swoole --host=0.0.0.0 --port=80" > /usr/local/etc/default-php-command; \
    else \
        echo -n "/usr/local/bin/php -d variables_order=EGPCS /var/www/html/artisan serve --host=0.0.0.0 --port=80" > /usr/local/etc/default-php-command; \
    fi

# Instalar helper para extensões PHP
ADD --chmod=0755 https://github.com/mlocati/docker-php-extension-installer/releases/latest/download/install-php-extensions /usr/local/bin/

# Timezone
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# Dependências do sistema
RUN apk update && apk upgrade && \
    apk add --no-cache \
    bash \
    su-exec \
    curl \
    wget \
    ca-certificates \
    zip \
    unzip \
    git \
    supervisor \
    sqlite \
    libcap \
    shadow \
    tzdata \
    procps \
    ncdu \
    screen \
    nano \
    python3 \
    py3-pip \
    py3-setuptools \
    libsodium-dev \
    brotli \
    librsvg \
    ffmpeg

# Chromedriver (Dusk / Pest browser testing)
RUN if [ "$WITH_CHROMEDRIVER" = "true" ]; then \
        apk add --no-cache chromium chromium-chromedriver; \
    fi

# Geckodriver (Dusk / Pest browser testing on Firefox)
RUN if [ "$WITH_GECKODRIVER" = "true" ]; then \
        apk add --no-cache firefox-esr geckodriver \
        && ln -s /usr/bin/firefox-esr /usr/bin/firefox; \
    fi

# Extensões PHP (swoole só entra quando WITH_OCTANE=true)
# vips fica fora do install-php-extensions: o REST da pecl.php.net vive quebrado
# pra esse pacote ("does not have REST dependency information available"), então
# compilamos direto do tarball abaixo.
RUN EXT="bcmath bz2 exif excimer gd igbinary intl ldap mbstring memcached opcache pcntl pcov pdo_pgsql pgsql redis sockets uv xdebug zip"; \
    if [ "$WITH_OCTANE" = "true" ]; then EXT="$EXT swoole"; fi; \
    install-php-extensions $EXT

# vips (build manual, ver comentário acima)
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

# Xdebug config (desabilitado por padrão)
RUN echo -e "xdebug.mode=off\n\
xdebug.client_host=host.docker.internal\n\
xdebug.client_port=9003\n\
xdebug.start_with_request=yes" > /usr/local/etc/php/conf.d/99-xdebug.ini

# PostgreSQL Client
RUN apk add --no-cache postgresql${POSTGRES_VERSION}-client || apk add --no-cache postgresql16-client

# Composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Node.js (do stage 1)
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# pnpm (instalado via npm)
RUN npm install -g pnpm

# Capabilities para bind em portas baixas
RUN setcap "cap_net_bind_service=+ep" /usr/local/bin/php

# Usuário sail + git safe directory
# (o gid alvo pode colidir com um grupo já existente na imagem base, ex.: dialout=20)
RUN existing_group="$(getent group $WWWGROUP | cut -d: -f1)"; \
    if [ -n "$existing_group" ]; then delgroup "$existing_group"; fi \
    && addgroup -g $WWWGROUP sail \
    && adduser -D -s /bin/bash -G sail -u 1337 sail \
    && git config --global --add safe.directory /var/www/html \
    && su sail -c "git config --global --add safe.directory /var/www/html"

# PHP Config - Opcache otimizado para Octane
RUN if [ "$WITH_OCTANE" = "true" ]; then \
        echo -e "opcache.enable=1\n\
opcache.memory_consumption=256\n\
opcache.interned_strings_buffer=64\n\
opcache.max_accelerated_files=30000\n\
opcache.validate_timestamps=1\n\
opcache.save_comments=1\n\
opcache.jit=1255\n\
opcache.jit_buffer_size=256M" > /usr/local/etc/php/conf.d/opcache.ini; \
    fi

RUN echo -e "memory_limit=512M\n\
upload_max_filesize=100M\n\
post_max_size=100M\n\
max_execution_time=60" > /usr/local/etc/php/conf.d/sail.ini

# Diretório de logs do supervisor
RUN mkdir -p /var/log/supervisor

COPY start-container /usr/local/bin/start-container
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf
RUN chmod +x /usr/local/bin/start-container

EXPOSE 80/tcp

ENTRYPOINT ["start-container"]
