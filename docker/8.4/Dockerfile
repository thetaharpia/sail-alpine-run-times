# =============================================================================
# Laravel Sail - Alpine (Desenvolvimento)
# =============================================================================
FROM node:24-alpine AS node

# =============================================================================
FROM php:8.4-cli-alpine

LABEL maintainer="Pedro Viana"

ARG WWWGROUP=1000
ARG POSTGRES_VERSION=17

WORKDIR /var/www/html

ENV TZ=America/Sao_Paulo
ENV SUPERVISOR_PHP_COMMAND="/usr/local/bin/php -d variables_order=EGPCS /var/www/html/artisan octane:start --server=frankenphp --host=0.0.0.0 --port=80 --admin-port=2019"
ENV SUPERVISOR_PHP_USER="sail"
ENV PYTHONWARNINGS="ignore::UserWarning:supervisor.options"

# Instalar helper para extensões PHP
ADD --chmod=0755 https://github.com/mlocati/docker-php-extension-installer/releases/latest/download/install-php-extensions /usr/local/bin/

# Install FrankenPHP
RUN curl https://frankenphp.dev/install.sh | sh \
    && mv frankenphp /usr/local/bin/ \
    && chmod +x /usr/local/bin/frankenphp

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
    ffmpeg \
    # Build tools for native dependencies
    build-base \
    gcc \
    g++ \
    make \
    libc-dev


# Extensões PHP (mesmo conjunto da produção + xdebug/pcov para dev)
RUN install-php-extensions \
    bcmath \
    bz2 \
    exif \
    excimer \
    gd \
    igbinary \
    intl \
    ldap \
    mbstring \
    memcached \
    opcache \
    pcntl \
    pcov \
    pdo_pgsql \
    pgsql \
    redis \
    sockets \
    uv \
    vips \
    xdebug \
    zip && \
    docker-php-source delete && \
    rm -rf /var/cache/apk/* /tmp/* /var/tmp/*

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

# Capabilities para bind em portas baixas
RUN setcap "cap_net_bind_service=+ep" /usr/local/bin/php

RUN addgroup -g $WWWGROUP sail \
    && adduser -D -s /bin/bash -G sail -u 1337 sail \
    && addgroup sail root \
    && git config --global --add safe.directory /var/www/html \
    && su sail -c "git config --global --add safe.directory /var/www/html"

RUN chown -R sail:sail /var/www/html

# Diretório de logs do supervisor
RUN mkdir -p /var/log/supervisor

COPY start-container /usr/local/bin/start-container
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf
RUN chmod +x /usr/local/bin/start-container

EXPOSE 80/tcp

ENTRYPOINT ["start-container"]
