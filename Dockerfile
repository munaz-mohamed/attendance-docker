# ---------- Node build stage (Vite / Filament assets) ----------
FROM node:20-alpine AS nodebuild

WORKDIR /app
RUN apk add --no-cache git

RUN git clone https://github.com/theloopcraft/attendance.git .

RUN if [ -f package-lock.json ]; then npm ci; else npm install; fi
RUN npm run build


# ---------- PHP runtime stage ----------
FROM php:8.2-fpm

RUN apt-get update && apt-get install -y \
    git unzip \
    libzip-dev \
    libpng-dev libjpeg-dev libfreetype6-dev \
    libonig-dev \
    libxml2-dev \
    libicu-dev \
    nginx supervisor default-mysql-client \
 && docker-php-ext-configure gd --with-freetype --with-jpeg \
 && docker-php-ext-install \
    pdo_mysql \
    zip \
    intl \
    gd \
 && rm -rf /var/lib/apt/lists/*

# Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Laravel working directory
WORKDIR /var/www

# Clone repo into temp dir, then move
RUN git clone https://github.com/theloopcraft/attendance.git /tmp/app \
 && cp -R /tmp/app/. /var/www \
 && rm -rf /tmp/app

# Install PHP deps
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Copy built frontend assets
COPY --from=nodebuild /app/public/build /var/www/public/build

# Permissions (Filament needs this)
RUN chown -R www-data:www-data /var/www \
 && chmod -R 775 storage bootstrap/cache

# Config files
COPY nginx.conf /etc/nginx/sites-available/default
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 80

ENTRYPOINT ["/entrypoint.sh"]
