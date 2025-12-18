#!/bin/sh
set -e

cd /var/www

echo "Waiting for MySQL to accept queries..."
until mysql -h"${DB_HOST}" -P"${DB_PORT}" -u"${DB_USERNAME}" -p"${DB_PASSWORD}" \
  --protocol=tcp --skip-ssl -e "SELECT 1" >/dev/null 2>&1; do
  sleep 2
done
echo "MySQL is ready."

# Create .env if missing
if [ ! -f .env ]; then
  echo ".env not found, creating from .env.example..."
  cp .env.example .env || true
fi

# Set/replace env keys in .env (no php -r)
set_env () {
  KEY="$1"
  VAL="$2"
  if grep -q "^${KEY}=" .env; then
    sed -i "s#^${KEY}=.*#${KEY}=${VAL}#g" .env
  else
    echo "${KEY}=${VAL}" >> .env
  fi
}

set_env APP_ENV "${APP_ENV:-production}"
set_env APP_DEBUG "${APP_DEBUG:-false}"
set_env APP_URL "${APP_URL:-http://localhost:8080}"

set_env DB_CONNECTION "${DB_CONNECTION:-mysql}"
set_env DB_HOST "${DB_HOST:-db}"
set_env DB_PORT "${DB_PORT:-3306}"
set_env DB_DATABASE "${DB_DATABASE:-attendance}"
set_env DB_USERNAME "${DB_USERNAME:-attendance}"
set_env DB_PASSWORD "${DB_PASSWORD:-secret}"

# Generate key if not set
if ! grep -q "^APP_KEY=" .env || grep -q "^APP_KEY=$" .env; then
  echo "Generating APP_KEY..."
  php artisan key:generate --force || true
fi

# Laravel basics
php artisan storage:link || true
php artisan migrate --force || true

# Cache (safe)
php artisan config:cache || true
php artisan route:cache || true
php artisan view:cache || true

echo "Starting supervisord..."
exec /usr/bin/supervisord -c /etc/supervisor/conf.d/supervisord.conf
