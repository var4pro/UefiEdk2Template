# Container layout
#/workspace/
#├── edk2/
#│   └── ...
#│
#└── UefiEdk2Template/
#    ├── compile_flags.txt      <-- Points to /workspace/edk2/...
#    └── ...

FROM ubuntu:26.04 AS builder
# Disabling interactive requests tzdata in installing process
ENV DEBIAN_FRONTEND=noninteractive

# 1) Minimal deps for EDK2 + BaseTools (rarely changes -> keeps heavy edk2 clone cached)
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    make \
    git \
    ca-certificates \
    python3 \
    uuid-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace
RUN git clone --depth 1 -b edk2-stable202608 https://github.com/tianocore/edk2.git \
    && cd edk2 \
    && git submodule update --init --recursive --depth 1 \
    && make -C BaseTools -j$(nproc)

# 2) Dev tooling, compilers & AFL++ (changing these won't re-clone edk2)
# gettext-base - envsubst (compile_flags.txt), nasm - edk2 asm, uuid-runtime - uuidgen
# gcc-15-plugin-dev - for building AFL++ gcc_plugin (afl-gcc-fast) against exact gcc-15
RUN apt-get update && apt-get install -y --no-install-recommends \
    cmake \
    bash \
    gettext-base \
    nasm \
    uuid-runtime \
    clang-22 \
    clang-tidy-22 \
    clang-format-22 \
    llvm-22-dev \
    libclang-22-dev \
    gcc-15 \
    g++-15 \
    gcc-15-plugin-dev \
    && rm -rf /var/lib/apt/lists/*

RUN ln -sf /usr/bin/clang-22 /usr/bin/clang \
    && ln -sf /usr/bin/clang++-22 /usr/bin/clang++ \
    && ln -sf /usr/bin/clang-tidy-22 /usr/bin/clang-tidy \
    && ln -sf /usr/bin/clang-format-22 /usr/bin/clang-format \
    && ln -sf /usr/bin/gcc-15 /usr/bin/gcc \
    && ln -sf /usr/bin/gcc-15 /usr/bin/cc \
    && ln -sf /usr/bin/g++-15 /usr/bin/g++ \
    && ln -sf /usr/bin/g++-15 /usr/bin/c++

# Ubuntu's afl++ package ships an afl-gcc-pass.so built against an older gcc-15 revision,
# failing GCC's strict plugin_default_version_check. Build AFL++ from source instead.
RUN git clone --depth 1 -b stable https://github.com/AFLplusplus/AFLplusplus.git /tmp/AFLplusplus \
    && make -C /tmp/AFLplusplus -j$(nproc) LLVM_CONFIG=llvm-config-22 all \
    && make -C /tmp/AFLplusplus -j$(nproc) gcc_plugin \
    && make -C /tmp/AFLplusplus LLVM_CONFIG=llvm-config-22 install \
    && rm -rf /tmp/AFLplusplus

ENV WORKSPACE_DIR_V=/workspace
WORKDIR /workspace/UefiEdk2Template
CMD ["bash", "-c", "cp -r /host_code/. /workspace/UefiEdk2Template && make init hook-check"]
