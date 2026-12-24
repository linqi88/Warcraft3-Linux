FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=zh_CN.UTF-8 \
    LC_ALL=zh_CN.UTF-8 \
    WAR3_LINUX_HOME=/opt/war3-runtime

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl locales xz-utils zstd unar p7zip-full \
    xvfb xauth x11-apps libgl1 libglx-mesa0 libegl1 libegl-mesa0 \
    libfreetype6 fonts-noto-cjk python3 \
    && sed -i 's/# zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/Warcraft3-Linux
COPY . /opt/Warcraft3-Linux/

# Pre-install Wine 11.23 New WoW64 (100% 64-bit Linux syscalls; zero :i386 packages needed!)
RUN ./war3-linux setup --install-wow64 --mute

ENTRYPOINT ["/opt/Warcraft3-Linux/docker/entrypoint.sh"]
CMD ["doctor"]
