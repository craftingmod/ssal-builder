FROM rust:1.90.0-bookworm@sha256:3914072ca0c3b8aad871db9169a651ccfce30cf58303e5d6f2db16d1d8a7e58f AS builder

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl unzip zip git \
        build-essential pkg-config cmake ninja-build \
        python3 file binutils e2fsprogs util-linux shellcheck \
        m4 secilc checkpolicy setools \
    && rm -rf /var/lib/apt/lists/*

ENV ANDROID_HOME=/opt/android-sdk \
    ANDROID_NDK_HOME=/opt/android-ndk

# Google publishes this checksum alongside NDK r30 for Linux x86_64.
RUN curl -fsSL https://dl.google.com/android/repository/android-ndk-r30-linux.zip -o /tmp/ndk.zip \
    && echo '5107f898313790e449e87eee2183d9a20602dee9  /tmp/ndk.zip' | sha1sum -c - \
    && unzip -q /tmp/ndk.zip -d /opt \
    && mv /opt/android-ndk-r30 "$ANDROID_NDK_HOME" \
    && rm /tmp/ndk.zip

RUN rustup target add aarch64-linux-android \
    && rustup component add rustfmt clippy

ENV CARGO_TARGET_DIR=/build/target \
    CC_aarch64_linux_android=${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android26-clang \
    AR_aarch64_linux_android=${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar
WORKDIR /src

COPY --from=eclipse-temurin:25-jdk-noble@sha256:92587adbac1fd834b99eec8f7730ea84cd31e950f298655c43097f156a5583ca \
    /opt/java/openjdk /opt/java/openjdk
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"

FROM builder AS android-sdk

RUN curl -fsSL https://dl.google.com/android/repository/commandlinetools-linux-15859902_latest.zip -o /tmp/sdk.zip \
    && echo '4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583  /tmp/sdk.zip' | sha256sum -c - \
    && mkdir -p "$ANDROID_HOME/cmdline-tools" \
    && unzip -q /tmp/sdk.zip -d "$ANDROID_HOME/cmdline-tools" \
    && mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest" \
    && rm /tmp/sdk.zip \
    && sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" \
    && yes | "$sdkmanager" --licenses >/dev/null \
    && "$sdkmanager" --install \
        'platform-tools' \
        'platforms;android-37.0' \
        'build-tools;36.0.0' \
        'cmake;3.22.1' \
    && mkdir -p "$ANDROID_HOME/ndk" \
    && ln -s "$ANDROID_NDK_HOME" "$ANDROID_HOME/ndk/30.0.16248370" \
    && test -f "$ANDROID_HOME/platforms/android-37.0/android.jar" \
    && test -f "$ANDROID_HOME/build-tools/36.0.0/lib/d8.jar"

FROM android-sdk AS ci

RUN curl -fsSL https://github.com/oven-sh/bun/releases/download/bun-v1.4.4/bun-linux-x64.zip -o /tmp/bun.zip \
    && echo 'bf8ccbfb2b0b80159e0f9a6d15c55317add8077534dbc6130a3edb52fccb395c  /tmp/bun.zip' | sha256sum -c - \
    && unzip -p /tmp/bun.zip bun-linux-x64/bun > /usr/local/bin/bun \
    && chmod +x /usr/local/bin/bun \
    && rm /tmp/bun.zip \
    && bun --version \
    && java -version

FROM builder AS dev

# The guest helper jars use d8.jar and android.jar from these SDK packages.
COPY --from=android-sdk $ANDROID_HOME/build-tools/ $ANDROID_HOME/build-tools/
COPY --from=android-sdk $ANDROID_HOME/platforms/ $ANDROID_HOME/platforms/
