# Based on upstream piler docker/Dockerfile (ubuntu 26.04), with OS security
# updates applied at build time. The .deb and start.sh are produced by build.sh.
FROM ubuntu:26.04

ARG PACKAGE
ARG TARGETARCH=amd64
ARG PILER_VERSION=unknown

LABEL description="piler ubuntu resolute image (security-patched rebuild)" \
      package="${PACKAGE}" \
      org.opencontainers.image.version="${PILER_VERSION}"

ENV DEBIAN_FRONTEND="noninteractive" \
    DISTRO="resolute" \
    PILER_USER="piler" \
    MYSQL_DATABASE="piler"

COPY ${PACKAGE}_${TARGETARCH}.deb /

# hadolint ignore=DL3008
RUN userdel -r ubuntu && \
    for i in 1 2 3; do apt-get update && apt-get -y upgrade --fix-missing && break || sleep 15; done && \
    apt-get install -y --no-install-recommends --fix-missing \
       wget openssl sysstat bsdextrautils catdoc unrtf poppler-utils nginx tnef sudo libtre5 cron ca-certificates curl rsyslog gnupg mariadb-client-core python3 python3-mysqldb libzip5 \
       php-cli php-cgi php-mysql php-fpm php-zip php-ldap php-gd php-curl php-xml php-memcached && \
    apt-get -y autoremove --purge && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    sed -i '/session    required     pam_loginuid.so/c\#session    required     pam_loginuid.so' /etc/pam.d/cron && \
    dpkg -i ${PACKAGE}_${TARGETARCH}.deb && \
    touch /etc/piler/MANTICORE && \
    ln -sf /etc/piler/piler-nginx.conf /etc/nginx/sites-enabled && \
    echo "www-data ALL=NOPASSWD: /etc/init.d/rc.piler reload" > /etc/sudoers.d/piler && \
    rm -f ${PACKAGE}_${TARGETARCH}.deb /etc/nginx/sites-enabled/default /etc/piler/piler.key /etc/piler/piler.pem /etc/piler/config-site.php && \
    cp -R /etc/piler /tmp/piler-conf && \
    crontab -u $PILER_USER /usr/share/piler/piler.cron

VOLUME ["/etc/piler"]
VOLUME ["/var/piler/store"]

EXPOSE 25 80 443

COPY start.sh /start.sh

CMD ["/start.sh"]
