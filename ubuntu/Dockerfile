FROM codercom/enterprise-base:ubuntu

USER root

RUN apt-get update && \
  apt-get install -y software-properties-common && \
  add-apt-repository ppa:ondrej/php && \
  apt-get update

RUN apt-get install -y \
  php8.4-cli \
  php8.4-common \
  php8.4-gd \
  php8.4-curl \
  php8.4-zip \
  php8.4-xml \
  php8.4-mbstring \
  php8.4-intl \
  php8.4-mysql \
  php8.4-opcache \
  zip \
  unzip \
  git \
  curl \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

USER coder
