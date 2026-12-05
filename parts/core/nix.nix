# Nix daemon settings, nh (rebuilds + weekly cleanup), registry pinning and nixpkgs config.
_: {
  flake.nixosModules.core-nix =
    {
      config,
      inputs,
      lib,
      ...
    }:

    let
      flakeInputs = lib.filterAttrs (_: v: lib.isType "flake" v) inputs;
    in
    {
      nix = {
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          warn-dirty = false;
          # Faster, quieter substitution (avoids "download buffer is full" stalls).
          download-buffer-size = 536870912;
          connect-timeout = 5;
          max-jobs = "auto";
          # keep build deps alive for direnv / dev shells
          keep-outputs = true;
          keep-derivations = true;
        };
        # Weekly dedup instead of auto-optimise-store, which hardlinks on every single store write
        # and slows every build.
        optimise.automatic = true;
        # pin the registry and NIX_PATH to this flake's inputs: no re-downloading nixpkgs on `nix run`
        registry = lib.mapAttrs (_: v: { flake = v; }) (
          lib.getAttrs [ "nixpkgs" "home-manager" ] flakeInputs
        );
        nixPath = lib.mapAttrsToList (name: _: "${name}=flake:${name}") config.nix.registry;
      };

      programs.nh = {
        enable = true;
        clean = {
          enable = true;
          extraArgs = "--keep-since 30d --keep 5";
        };
        flake = "/home/jano/Proyectos/MyNixOS";
      };

      nixpkgs.config.allowUnfree = true;
    };
}
