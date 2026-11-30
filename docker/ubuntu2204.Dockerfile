# Hex Linux release build environment on Ubuntu 22.04 (glibc 2.35).
#
# Adapted from upstream anomalyco/hex packaging/linux/build.Dockerfile
# (Debian 12, glibc 2.36). Building here makes the executable run on
# Ubuntu 22.04 LTS. Ubuntu 22.04 already ships libstdc++ from GCC 12
# (GLIBCXX_3.4.30), so compiling with g++-12 adds no runtime dependency.
#
# Ubuntu 22.04's Vulkan headers and glslc are too old for ggml's Vulkan
# backend, so both are built from source exactly as upstream does. They are
# build tools only; the executable loads the system's libvulkan.so.1.
FROM ubuntu:22.04

ARG VULKAN_HEADERS_TAG=v1.4.341
ARG SHADERC_TAG=v2026.1

RUN apt-get update \
  && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential ca-certificates clang cmake curl file g++-12 gcc-12 git jq \
    libasound2-dev libclang-dev libfontconfig1-dev libfreetype-dev libopenblas-dev \
    libssl-dev libvulkan-dev libx11-xcb-dev libxcursor-dev libxi-dev \
    libxkbcommon-x11-dev libxrandr-dev make ninja-build openssl pkg-config \
    python3 python3-pip xxd \
  && rm -rf /var/lib/apt/lists/*

# Ubuntu 22.04 ships CMake 3.22; current shaderc / SPIRV-Tools want newer.
RUN pip3 install --no-cache-dir 'cmake>=3.28,<4' \
  && cmake --version

ENV CC=gcc-12 CXX=g++-12

RUN git clone --depth 1 --branch "${VULKAN_HEADERS_TAG}" https://github.com/KhronosGroup/Vulkan-Headers /tmp/vulkan-headers \
  && cmake -S /tmp/vulkan-headers -B /tmp/vulkan-headers/build -G Ninja \
  && cmake --install /tmp/vulkan-headers/build \
  && rm -rf /tmp/vulkan-headers

RUN git clone --depth 1 --branch "${SHADERC_TAG}" https://github.com/google/shaderc /tmp/shaderc \
  && cd /tmp/shaderc \
  && ./utils/git-sync-deps \
  && cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSHADERC_SKIP_TESTS=ON \
    -DSHADERC_SKIP_EXAMPLES=ON -DSHADERC_SKIP_COPYRIGHT_CHECK=ON -DSPIRV_SKIP_TESTS=ON \
    -DENABLE_GLSLANG_BINARIES=OFF \
  && cmake --build build --target glslc_exe \
  && install -m755 build/glslc/glslc /usr/local/bin/glslc \
  && cmake -S third_party/spirv-headers -B build/spirv-headers -G Ninja \
  && cmake --install build/spirv-headers \
  && cd / && rm -rf /tmp/shaderc

# Rust (the crate uses edition 2024). Upstream's installer test refuses to run
# as root, so the build runs as the CI user: keep the toolchain world-writable.
ENV RUSTUP_HOME=/opt/rust/rustup CARGO_HOME=/opt/rust/cargo
ENV PATH=/opt/rust/cargo/bin:$PATH
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain stable --no-modify-path \
  && chmod -R a+rwX /opt/rust \
  && rustc --version

RUN git config --system --add safe.directory '*'
