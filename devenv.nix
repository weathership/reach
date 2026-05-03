{ pkgs, lib, config, inputs, ... }:

{
  dotenv.enable = true;

  # ── Languages / toolchain ───────────────────────────────────────
  # Pin to gcc 14 — the asf-kudu thirdparty build (postgres 17.2 in
  # particular) doesn't compile under gcc 15's C23-by-default mode
  # because PG's c.h carries a `typedef unsigned char bool` that
  # collides with the C23 keyword. The user's previous successful
  # thirdparty build was on gcc 14.3.
  languages.cplusplus.enable = true;
  languages.python = {
    enable = true;
    package = pkgs.python312;
    uv.enable = true;
  };

  # ── Packages ────────────────────────────────────────────────────
  packages = with pkgs; [
    # Compiler toolchain (gcc 14 — see comment in `languages` block).
    gcc14
    gdb

    # Build toolchain
    cmake
    ninja
    pkg-config
    just
    mdbook

    # Autotools & friends — required for Kudu thirdparty source builds
    # (gperftools, libev, lz4, etc. all run autoreconf/configure).
    autoconf
    automake
    gnumake
    gnupatch
    libtool
    flex          # used by gperftools and a few others
    perl          # used by openssl + several thirdparty configure scripts

    # Source-fetching / archiving
    curl
    unzip

    # Misc CLI utilities the Kudu build expects on PATH
    which
    lsb-release
    xxd
    gh            # github CLI for PRs / releases

    # Kudu build dependencies (mirroring asf-kudu/devenv.nix)
    krb5            # Kerberos: kudu_security depends on libkrb5/gssapi
    cyrus_sasl      # SASL: required by kudu_client at link time
    openssl

    # IPC / messaging
    aeron-cpp       # provides aeronmd + libaeron_client_shared

    # Optional Java (some Kudu codegen targets need protoc/javac)
    jdk8_headless
  ];

  # ── Environment ─────────────────────────────────────────────────
  # CMake hint paths so FindCyrusSASL/FindKerberos resolve when
  # building the Kudu submodule. Mirrors asf-kudu/devenv.nix:540-555.
  env = {
    AERON_DIR = "/dev/shm/aeron-$USER";
    REACH_BUILD_DIR = "$DEVENV_ROOT/build";
    # Force the kudu thirdparty build (and our own builds) to use gcc 14.
    CC  = "${pkgs.gcc14}/bin/gcc";
    CXX = "${pkgs.gcc14}/bin/g++";
    CMAKE_PREFIX_PATH = lib.makeSearchPath ":" [
      "${pkgs.cyrus_sasl.dev}"
      "${pkgs.cyrus_sasl.out}"
      "${pkgs.krb5.dev}"
      "${pkgs.krb5}"
      "${pkgs.aeron-cpp}"
    ];
    CMAKE_LIBRARY_PATH = lib.makeSearchPath "/lib" [
      "${pkgs.glibc}"
      "${pkgs.krb5}"
      "${pkgs.cyrus_sasl}"
    ];
  };

  # ── Processes (devenv up) ───────────────────────────────────────
  processes.aeron-driver.exec = ''
    set -euo pipefail
    AERON_DIR="/dev/shm/aeron-$(whoami)"
    if [ -d "$AERON_DIR" ]; then
      rm -rf "$AERON_DIR"
    fi
    mkdir -p "$AERON_DIR"
    exec aeronmd
  '';

  # ── Tasks ───────────────────────────────────────────────────────
  tasks = {
    "reach:configure".exec = "just configure";
    "reach:build".exec     = "just build";
    "reach:test".exec      = "just test";
    "reach:docs".exec      = "just docs-serve";
  };

  # ── Pre-commit hooks (placeholder — wire up once enabled) ────────
  # pre-commit.hooks.clang-format.enable = true;
}
