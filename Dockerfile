# Wasal on Back4app Containers (free tier: 0.25 CPU / 256 MB).
# Lean runtime on purpose: php-fpm + nginx only, no `artisan serve` worker pool
# and no Reverb process, so the whole thing fits in 256 MB.
FROM php:8.5-fpm

RUN apt-get update && apt-get install -y --no-install-recommends \
        git libpng-dev libjpeg62-turbo-dev libwebp-dev libonig-dev libxml2-dev libzip-dev libsqlite3-dev \
        pkg-config unzip nginx gettext-base libpq-dev \
    && docker-php-ext-configure gd --with-jpeg --with-webp \
    && docker-php-ext-install pdo_sqlite pdo_pgsql pgsql mbstring gd zip pcntl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Same code that was running on alwaysdata.
RUN git clone https://github.com/mohamedahmaddev/wasal.git /tmp/app \
    && cd /tmp/app && git checkout -q 1832a4d && rm -rf .git \
    && cp -a /tmp/app/. /var/www/html/ && rm -rf /tmp/app

WORKDIR /var/www/html

RUN composer install --no-dev --optimize-autoloader --no-interaction \
    && cp docker/php.ini /usr/local/etc/php/conf.d/wasal.ini

COPY entrypoint.sh /entrypoint.sh
COPY nginx.conf.template /var/www/html/docker/b4a-nginx.conf.template
COPY php-fpm.conf /usr/local/etc/php-fpm.d/zz-wasal.conf
RUN chmod +x /entrypoint.sh \
    && mkdir -p storage/app/public storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache

ENV PORT=8080
EXPOSE 8080
ENTRYPOINT ["/entrypoint.sh"]
