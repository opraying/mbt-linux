# Linux test image: real libgtk-4.so.1 + Xvfb + MoonBit.
# Build: docker build -t mbt-linux-ci scripts/docker   (scripts/test-linux-docker.sh does it)
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential pkg-config python3 curl ca-certificates git xz-utils unzip \
      libgtk-4-dev libglib2.0-dev libadwaita-1-dev gir1.2-adw-1 xvfb xauth dbus-x11 libgl1-mesa-dri \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
ENV PATH="/root/.moon/bin:${PATH}"
WORKDIR /work
