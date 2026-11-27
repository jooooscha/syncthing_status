{
  description = "A simple Rust project built with crane";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    crane.url = "github:ipetkov/crane";
    flake-utils.url = "github:numtide/flake-utils";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, crane, flake-utils, rust-overlay, ... }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ (import rust-overlay) ];
        };

        # Use the toolchain pinned in rust-toolchain.toml if present,
        # otherwise fall back to latest stable.
        rustToolchain =
          if builtins.pathExists ./rust-toolchain.toml
          then pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml
          else pkgs.rust-bin.stable.latest.default.override {
            extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
          };

        craneLib = (crane.mkLib pkgs).overrideToolchain rustToolchain;

        # Keep Cargo sources plus any extra files you need (e.g. .sql, assets)
        src = craneLib.cleanCargoSource ./.;

        commonArgs = {
          inherit src;
          strictDeps = true;

          buildInputs = [
            # Add runtime libraries here, e.g. pkgs.openssl
            pkgs.openssl
          ];

          nativeBuildInputs = [
            pkgs.pkg-config
          ];
        };

        # Build dependencies only, so they are cached across source changes
        cargoArtifacts = craneLib.buildDepsOnly commonArgs;

        syncthing_status = craneLib.buildPackage (commonArgs // {
          inherit cargoArtifacts;
          doCheck = false; # tests run separately via `checks.nextest`
        });
      in
      {
        packages.default = syncthing_status;
        # apps.default = flake-utils.lib.mkApp {
        #   drv = syncthing_status;
        # };
      });
}
