FROM debian:buster-slim AS baseline
RUN printf '%s\n' 'deb http://archive.debian.org/debian buster main' 'deb http://archive.debian.org/debian-security buster/updates main' > /etc/apt/sources.list

FROM baseline AS native-builder
RUN apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends gcc libc6-dev pkg-config libx11-dev libxtst-dev \
       libxkbcommon-x11-dev libx11-xcb-dev libxt-dev libxrandr-dev g++ make unzip autoconf automake libtool libpng-dev libjpeg-dev libwebp-dev libtiff-dev liblcms2-dev libxml2-dev zlib1g-dev libfreetype6-dev libopenjp2-7-dev libheif-dev libbz2-dev liblzma-dev liblqr-1-0-dev \
    && rm -rf /var/lib/apt/lists/*
COPY build-native.sh /usr/local/bin/build-native
COPY xkbcommon-compat.h /usr/local/include/xkbcommon-compat.h

FROM baseline AS validation
RUN apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends binutils dbus-x11 desktop-file-utils x11-utils xauth xvfb \
    && rm -rf /var/lib/apt/lists/*
COPY verify.sh /usr/local/bin/verify-syncclipboard
ENTRYPOINT ["bash", "/usr/local/bin/verify-syncclipboard"]
