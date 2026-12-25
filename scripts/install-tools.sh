#!/usr/bin/env bash
# Installs the CLIs devbox doesn't package at the versions used in the video.
set -euo pipefail
HOLMES_VERSION=0.50.0
K8SGPT_VERSION=0.4.41
KUBE_Q_VERSION=1.9.0
KAGENT_VERSION=1.1.1
OPENCODE_VERSION=2.6.7
BIN=$PWD/.bin
mkdir -p $BIN
OS=$(uname -s); ARCH=$(uname -m)
if [ ! -x $BIN/holmes/holmes ]; then
    case "$OS-$ARCH" in
        Darwin-arm64) HOS=darwin-arm64 ;;
        Linux-x86_64) HOS=linux-amd64 ;;
        *) echo "No HolmesGPT build for $OS-$ARCH; install it from https://holmesgpt.dev" >&2; HOS="" ;;
    esac
    if [ -n "$HOS" ]; then
        curl -sSfL -o /tmp/holmes.zip https://github.com/HolmesGPT/holmesgpt/releases/download/$HOLMES_VERSION/holmes-$HOS-$HOLMES_VERSION.zip
        unzip -q -o /tmp/holmes.zip -d $BIN/holmes-dist && rm /tmp/holmes.zip
        ln -sf $BIN/holmes-dist/holmes/holmes $BIN/holmes
    fi
fi
if [ ! -x $BIN/k8sgpt ]; then
    KARCH=$ARCH; [ "$ARCH" = aarch64 ] && KARCH=arm64
    curl -sSfL https://github.com/k8sgpt-ai/k8sgpt/releases/download/v$K8SGPT_VERSION/k8sgpt_${OS}_${KARCH}.tar.gz | tar xz -C $BIN k8sgpt
fi
if [ ! -x $BIN/kq ]; then
    python3 -m venv $PWD/.venv
    $PWD/.venv/bin/pip install --quiet kube-q==$KUBE_Q_VERSION
    ln -sf $PWD/.venv/bin/kq $BIN/kq
fi
if [ ! -x $BIN/kagent ]; then
    GOOS=$(echo $OS | tr A-Z a-z); GOARCH=$ARCH
    [ "$ARCH" = x86_64 ] && GOARCH=amd64; [ "$ARCH" = aarch64 ] && GOARCH=arm64
    curl -sSfL -o $BIN/kagent https://github.com/kagent-dev/kagent/releases/download/v$KAGENT_VERSION/kagent-$GOOS-$GOARCH
    chmod +x $BIN/kagent
fi
if [ ! -x $BIN/opencode ] || [ "$($BIN/opencode --version 2>/dev/null)" != "opencode v$OPENCODE_VERSION" ]; then
    case "$OS-$ARCH" in
        Darwin-arm64) OC=darwin-arm64.zip ;;
        Darwin-x86_64) OC=darwin-x64.zip ;;
        Linux-x86_64) OC=linux-x64.tar.gz ;;
        Linux-aarch64) OC=linux-arm64.tar.gz ;;
    esac
    URL=https://github.com/anomalyco/opencode/releases/download/v$OPENCODE_VERSION/opencode-$OC
    case $OC in
        *.zip) curl -sSfL -o /tmp/opencode.zip $URL && unzip -q -o /tmp/opencode.zip -d $BIN && rm /tmp/opencode.zip ;;
        *) curl -sSfL $URL | tar xz -C $BIN opencode ;;
    esac
fi
[ "$OS" = Darwin ] && xattr -dr com.apple.quarantine $BIN 2>/dev/null || true
