# syntax=docker/dockerfile:1

# ------------------------------------------------------------------ base
FROM php:8.3-fpm-alpine AS base

# pdo_pgsql: PostgreSQL; amqp: Messenger RabbitMQ transport;
# pcntl: graceful SIGTERM handling in messenger:consume; apcu/opcache: hot caches.
RUN apk add --no-cache icu-libs libpq rabbitmq-c \
 && apk add --no-cache --virtual .build-deps $PHPIZE_DEPS icu-dev libpq-dev rabbitmq-c-dev linux-headers \
 && docker-php-ext-install -j"$(nproc)" intl pdo_pgsql opcache pcntl \
 && pecl install amqp apcu \
 && docker-php-ext-enable amqp apcu \
 && apk del .build-deps \
 && rm -rf /tmp/pear

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# ------------------------------------------------------------------ prod
# docker build --target prod -t pulsetick/core-symfony .
FROM base AS prod

ENV APP_ENV=prod APP_DEBUG=0

RUN { \
      echo 'opcache.preload=/var/www/html/config/preload.php'; \
      echo 'opcache.preload_user=www-data'; \
      echo 'opcache.validate_timestamps=0'; \
      echo 'opcache.memory_consumption=256'; \
      echo 'opcache.max_accelerated_files=20000'; \
      echo 'realpath_cache_size=4096K'; \
      echo 'realpath_cache_ttl=600'; \
    } > /usr/local/etc/php/conf.d/zz-prod.ini

COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-progress --no-interaction

COPY . .
RUN composer dump-autoload --no-dev --classmap-authoritative \
 && php bin/console cache:warmup \
 && chown -R www-data:www-data var

# ------------------------------------------------------------------ dev (default target, used by docker-compose.yml)
FROM base AS dev
