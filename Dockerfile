FROM alpine:3.25

ENV NGINX_VERSION=1.30.9
ENV php_conf=/etc/php85/php.ini
ENV www_conf=/etc/php85/php-fpm.d/www.conf
ENV fpm_conf=/etc/php85/php-fpm.conf
ENV COMPOSER_VERSION=2.11.4

# Base tools, Nginx, Supervisor, Python (opsional jika dipakai start.sh / tools)
RUN apk add --no-cache \
        bash \
        ca-certificates \
        curl \
        git \
        openssh-client \
        rsync \
        nano \
        vim \
        tzdata \
        nginx \
        supervisor \
        autoconf \
        gcc \
        g++ \
        make \
        pkgconfig \
        libmcrypt-dev \
        python3 \
        py3-pip \
        php85 \
        php85-fpm \
        php85-cli \
        php85-common \
        php85-dev \
        php85-curl \
        php85-gd \
        php85-intl \
        php85-mbstring \
        php85-mysqli \
        php85-pdo_mysql \
        php85-openssl \
        php85-phar \
        php85-session \
        php85-xml \
        php85-simplexml \
        php85-dom \
        php85-xmlreader \
        php85-xmlwriter \
        php85-xsl \
        php85-zip \
        php85-bcmath \
        php85-bz2 \
        php85-soap \
        php85-ldap \
        php85-imap \
        php85-fileinfo \
        php85-iconv \
        php85-ctype \
        php85-sqlite3 \
        php85-ftp \
        php85-gettext \
        php85-shmop \
        php85-sockets \
        php85-sysvmsg \
        php85-sysvsem \
        php85-sysvshm \
        php85-pecl-imagick \
        php85-pecl-redis \
        php85-pecl-apcu \
        php85-pecl-memcached \
        php-pear \
    && mkdir -p /run/php /run/nginx /var/log/nginx /etc/nginx/conf.d

# Install mcrypt
RUN pecl channel-update pecl.php.net \
    && printf "\n" | pecl install mcrypt \
    && echo 'extension=mcrypt.so' > /etc/php85/conf.d/21_mcrypt.ini



# Composer (lebih stabil dibanding curl saat DNS/jaringan fluktuatif)
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer

# Pastikan user/group nginx ada dan hak akses log/webroot sesuai
RUN addgroup -S nginx 2>/dev/null || true \
    && adduser -S -D -H -G nginx -s /sbin/nologin nginx 2>/dev/null || true \
    && chown -R nginx:nginx /var/log/nginx /run/nginx

# Konfigurasi PHP-FPM, php.ini & Unix Socket
RUN mkdir -p /run/php && chown -R nginx:nginx /run/php \
    && sed -i -e "s/error_reporting =.*/error_reporting = E_ALL/g" ${php_conf} \
    && sed -i -e "s~;error_log = syslog~error_log = /dev/stderr~g" ${php_conf} \
    && sed -i -e "s/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/g" ${php_conf} \
    && sed -i -e "s/memory_limit\s*=\s*.*/memory_limit = 256M/g" ${php_conf} \
    && sed -i -e "s/upload_max_filesize\s*=\s*2M/upload_max_filesize = 100M/g" ${php_conf} \
    && sed -i -e "s/post_max_size\s*=\s*8M/post_max_size = 100M/g" ${php_conf} \
    && sed -i -e "s/variables_order = \"GPCS\"/variables_order = \"EGPCS\"/g" ${php_conf} \
    && sed -i -e "s/;catch_workers_output\s*=\s*yes/catch_workers_output = yes/g" ${www_conf} \
    && sed -i -e "s/pm.max_children = 5/pm.max_children = 4/g" ${www_conf} \
    && sed -i -e "s/pm.start_servers = 2/pm.start_servers = 3/g" ${www_conf} \
    && sed -i -e "s/pm.min_spare_servers = 1/pm.min_spare_servers = 2/g" ${www_conf} \
    && sed -i -e "s/pm.max_spare_servers = 3/pm.max_spare_servers = 4/g" ${www_conf} \
    && sed -i -e "s/pm.max_requests = 500/pm.max_requests = 200/g" ${www_conf} \
    && sed -i -e "s/^user = .*/user = nginx/g" ${www_conf} \
    && sed -i -e "s/^group = .*/group = nginx/g" ${www_conf} \
    && sed -i -e "s/^;clear_env = no$/clear_env = no/" ${www_conf} \
    && sed -i -e "s|^listen = .*|listen = /run/php/php-fpm.sock|g" ${www_conf} \
    && sed -i -e "s|^;listen\.owner = .*|listen.owner = nginx|g" ${www_conf} \
    && sed -i -e "s|^;listen\.group = .*|listen.group = nginx|g" ${www_conf} \
    && sed -i -e "s|^;listen\.mode = .*|listen.mode = 0660|g" ${www_conf}
# pm.max_children=4 itu kecil gampang lemot sesuaikan dengan kebutuhan
# pm.max_children = Available RAM for PHP-FPM (MB) ÷ Average RAM per PHP worker (MB)

RUN cp ${php_conf} ${php_conf}.orig \
    && touch  /etc/auto_prepend_file.php \
    && sed \
        -e 's/short_open_tag = Off/short_open_tag = On/g' \
        -e 's/expose_php = On/expose_php = Off/g' \
        -e 's/; max_input_vars = 1000/max_input_vars = 1000000/g' \
        -e 's/default_socket_timeout = 60/; default_socket_timeout = 60/g' \
        -e 's/auto_prepend_file =/auto_prepend_file = \/etc\/auto_prepend_file.php/g' \
        -e 's/html_errors = On/html_errors = Off/g' \
        ${php_conf}.orig > ${php_conf}

# Add esoftplay tools
RUN git clone --depth=1 https://github.com/esoftplay/tools.git /opt/tools

# Configs & scripts
COPY ./supervisord.conf /etc/supervisord.conf
COPY ./default.conf /etc/nginx/conf.d/default.conf
COPY ./nginx.conf /etc/nginx/nginx.conf
COPY html /usr/share/nginx/html
COPY ./start.sh /start.sh
RUN chmod +x /start.sh
RUN chown -Rf nginx:nginx /usr/share/nginx/html

EXPOSE 80

CMD ["/start.sh"]
