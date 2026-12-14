FROM debian:buster-slim
RUN printf '%s\n' 'deb http://archive.debian.org/debian buster main' > /etc/apt/sources.list \
    && apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends binutils dbus-x11 desktop-file-utils x11-utils xauth xvfb \
    && rm -rf /var/lib/apt/lists/*
COPY verify.sh /usr/local/bin/verify-syncclipboard
ENTRYPOINT ["bash", "/usr/local/bin/verify-syncclipboard"]
