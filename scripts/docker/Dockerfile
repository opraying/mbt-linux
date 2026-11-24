# Linux test image: real libgtk-4.so.1 + Xvfb + MoonBit.
# Build: docker build -t mbt-linux-ci scripts/docker   (scripts/test-linux-docker.sh does it)
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential pkg-config python3 nodejs curl ca-certificates git xz-utils unzip \
      libgtk-4-dev libglib2.0-dev libadwaita-1-dev gir1.2-adw-1 \
      librsvg2-dev gir1.2-rsvg-2.0 libsecret-1-dev gir1.2-secret-1 \
      libnotify-dev gir1.2-notify-0.7 libsoup-3.0-dev gir1.2-soup-3.0 \
      libgtksourceview-5-dev gir1.2-gtksource-5 \
      libgstreamer1.0-dev gir1.2-gstreamer-1.0 \
      libgstreamer-plugins-base1.0-dev gir1.2-gst-plugins-base-1.0 gstreamer1.0-plugins-base \
      libwebkitgtk-6.0-dev gir1.2-webkit-6.0 \
      xvfb xauth dbus-x11 libgl1-mesa-dri \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
ENV PATH="/root/.moon/bin:${PATH}"
WORKDIR /work
