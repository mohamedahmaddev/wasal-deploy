#!/bin/sh
set -e

cd /var/www/html

[ -f .env ] || cp .env.example .env

# Laravel's loader gives the .env file priority over the process environment, so
# every runtime value is written into .env from the real environment first.
set_env() {
    key="$1"; value="$2"
    [ -n "$value" ] || return 0
    if grep -q "^${key}=" .env; then
        awk -v k="$key" -v v="$value" 'BEGIN{FS=OFS="="} $1==k{print k"="v; next} {print}' .env > .env.tmp && mv .env.tmp .env
    else
        printf '%s=%s\n' "$key" "$value" >> .env
    fi
}

set_env APP_ENV "${APP_ENV:-production}"
set_env APP_DEBUG "${APP_DEBUG:-false}"
set_env APP_URL "${APP_URL:-}"
set_env BROADCAST_CONNECTION "${BROADCAST_CONNECTION:-log}"

grep -oE '^[A-Z0-9_]+=' .env.example | tr -d '=' | while read -r key; do
    eval "value=\${$key-}"
    if [ -n "$value" ]; then set_env "$key" "$value"; fi
done

grep -qE '^APP_KEY=base64:' .env || php artisan key:generate --force

mkdir -p storage/app/public storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

# Schema only. No seeding: this instance shares the production database.
php artisan migrate --force
php artisan optimize --quiet 2>/dev/null || true
php artisan storage:link 2>/dev/null || true

envsubst '${PORT}' < docker/b4a-nginx.conf.template > /tmp/nginx.conf

php-fpm -D
exec nginx -c /tmp/nginx.conf -p /etc/nginx -g 'daemon off;'
