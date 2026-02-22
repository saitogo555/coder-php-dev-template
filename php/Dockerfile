FROM php:8.4.18-apache

# Install system packages and libraries required for PHP extensions
RUN apt-get update && apt-get install -y --no-install-recommends \
  libfreetype6-dev \
  libjpeg62-turbo-dev \
  libpng-dev \
  libwebp-dev \
  libzip-dev \
  zip \
  unzip \
  libxml2-dev \
  libonig-dev \
  libicu-dev \
  libcurl4-openssl-dev \
  && rm -rf /var/lib/apt/lists/*

# Installing GD Extensions
RUN docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
  && docker-php-ext-install -j$(nproc) gd

# Other Standard Extension Installations
RUN docker-php-ext-install -j$(nproc) \
  zip \
  xml \
  mbstring \
  intl \
  curl \
  pdo \
  pdo_mysql \
  mysqli \
  opcache

# Copy configuration files
COPY php.ini /etc/php/8.4/apache2/conf.d/99-custom.ini
COPY opcache.ini /etc/php/8.4/mods-available/opcache.ini

# Enable .htaccess
RUN a2enmod rewrite \
  && sed -ri 's!AllowOverride None!AllowOverride All!g' /etc/apache2/apache2.conf

# Install Composer
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
RUN chmod +x /usr/local/bin/composer \
  && composer --version
