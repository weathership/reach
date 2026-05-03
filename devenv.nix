{ pkgs, lib, config, inputs, ... }:

{
  dotenv.enable = true;

  # ── Languages / toolchain ───────────────────────────────────────
  languages.cplusplus.enable = true;
  languages.python = {
    enable = true;
    package = pkgs.python312;
    uv.enable = true;
  };

  # ── Packages ────────────────────────────────────────────────────
  packages = with pkgs; [
    # Build toolchain
    cmake
    ninja
    pkg-config
    just
    mdbook

    # Kudu build dependencies (mirroring asf-kudu/devenv.nix)
    krb5        # Kerberos: kudu_security depends on libkrb5/gssapi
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
