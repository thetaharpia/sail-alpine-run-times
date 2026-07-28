# Laravel Sail Alpine

Alternativa ao Laravel Sail usando Alpine Linux para imagens Docker menores e mais rápidas.

Imagens publicadas em [`pedrovian4/laravel-sail-alpine`](https://hub.docker.com/r/pedrovian4/laravel-sail-alpine) no Docker Hub.

## Imagens Disponíveis

| Diretório | PHP | Runtime (octane) |
|-----------|-----|-------------------|
| `docker/8.4` | 8.4 | FrankenPHP |
| `docker/8.5` | 8.5 | Swoole |

## Tags

Cada versão de PHP gera 8 tags combinando 3 toggles: octane on/off, chromedriver, geckodriver.

| Tag | Octane | Chromedriver | Geckodriver |
|-----|:------:|:------------:|:-----------:|
| `8.5` | ✅ | | |
| `8.5-chrome` | ✅ | ✅ | |
| `8.5-gecko` | ✅ | | ✅ |
| `8.5-chrome-gecko` | ✅ | ✅ | ✅ |
| `8.5-no-octane` | | | |
| `8.5-no-octane-chrome` | | ✅ | |
| `8.5-no-octane-gecko` | | | ✅ |
| `8.5-no-octane-chrome-gecko` | | ✅ | ✅ |

O mesmo conjunto existe para `8.4`. `latest` aponta para `8.5` (octane ligado, sem browser drivers).

Sem octane, o container roda via `artisan serve` (8.5) ou o servidor PHP embutido (8.4, sem FrankenPHP instalado).
Com octane, 8.5 usa `octane:start --server=swoole` e 8.4 usa `octane:start --server=frankenphp`.

## Instalação num projeto Laravel

Rode dentro da raiz do projeto (onde fica o `artisan`):

```bash
curl -fsSL https://raw.githubusercontent.com/thetaharpia/sail-alpine-run-times/main/scripts/install.sh | bash -s -- --php=8.5 --chrome
```

Isso copia `docker/<versão>/*` e `docker/pgsql/*` pro projeto e gera um `compose.yaml`
(se já existir um, ele não é sobrescrito — o script só imprime o trecho pra colar).

Opções: `--php=8.4|8.5`, `--octane`/`--no-octane`, `--chrome`, `--gecko`, `--force` (sobrescreve `docker/<versão>` existente).

## Uso

### Pull direto do Docker Hub

```yaml
services:
  laravel.test:
    image: 'pedrovian4/laravel-sail-alpine:8.5-chrome'
    ports:
      - '${APP_PORT:-80}:80'
    environment:
      WWWUSER: '${WWWUSER}'
      LARAVEL_SAIL: 1
```

### Build local a partir do contexto

```yaml
services:
  laravel.test:
    build:
      context: ./docker/8.5
      dockerfile: Dockerfile
      args:
        WWWGROUP: '${WWWGROUP}'
        WITH_OCTANE: 'true'
        WITH_CHROMEDRIVER: 'true'
        WITH_GECKODRIVER: 'false'
```

Apps rodando com octane precisam do pacote `laravel/octane` (+ `ext-swoole` no caso do 8.5) instalado, via `php artisan octane:install`.

## Build e push da matriz completa

```bash
REPO=pedrovian4/laravel-sail-alpine ./scripts/build-and-push.sh

# dry-run só pra ver a matriz de tags sem buildar nada
DRY_RUN=1 ./scripts/build-and-push.sh

# build single-arch pra testar local mais rápido
PLATFORMS=linux/amd64 REPO=pedrovian4/laravel-sail-alpine PHP_VERSIONS=8.5 ./scripts/build-and-push.sh
```

## Extensões PHP Incluídas

bcmath, bz2, exif, excimer, gd, igbinary, intl, ldap, mbstring, memcached, opcache, pcntl, pcov, pdo_pgsql, pgsql, redis, sockets, uv, vips, xdebug, zip (+ swoole quando octane está ligado no 8.5)

## Recursos

- Node.js 24 + pnpm
- Composer
- PostgreSQL Client
- Supervisor
- Xdebug (desabilitado por padrão)
