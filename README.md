# Laravel Sail Alpine

Alternativa ao Laravel Sail usando Alpine Linux para imagens Docker menores e mais rápidas.

## Imagens Disponíveis

| Diretório | PHP | Runtime |
|-----------|-----|---------|
| `docker/8.4` | 8.4 | FrankenPHP |
| `docker/8.5` | 8.5 | Swoole |

## Uso

Copie o conteúdo do diretório desejado para seu projeto e ajuste o `docker-compose.yml`.

```yaml
services:
  laravel.test:
    build:
      context: ./docker/8.4
      dockerfile: Dockerfile
```

## Extensões PHP Incluídas

bcmath, bz2, exif, excimer, gd, igbinary, intl, ldap, mbstring, memcached, opcache, pcntl, pcov, pdo_pgsql, pgsql, redis, sockets, uv, vips, xdebug, zip

## Recursos

- Node.js 24
- Composer
- PostgreSQL Client
- Supervisor
- Xdebug (desabilitado por padrão)
