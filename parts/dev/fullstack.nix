# Full-stack development: editors (VSCodium + Zed), compilers, Rust (cargo), language tooling, Nix tooling, nix-ld.
_: {
  flake.nixosModules.dev-fullstack =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.dev.fullstack;
    in
    {
      options.modules.dev.fullstack = lib.mkEnableOption "full-stack development tools";

      config = lib.mkIf cfg {
        environment.systemPackages = with pkgs; [
          vscodium
          zed-editor # native Wayland/Vulkan; use zed-editor-fhs if downloaded LSPs misbehave
          gcc
          gdb
          clang-tools
          cmake
          cargo
          rustc
          rustup
          ninja
          pkg-config
          python3
          ruff
          uv
          nixd
          nixfmt
        ];

        programs.direnv = {
          enable = true;
          nix-direnv.enable = true;
        };

        programs.nix-ld = {
          enable = true;
          libraries = with pkgs; [
            stdenv.cc.cc.lib
            zlib
            openssl
          ];
        };
      };
    };
}
