# Packages, apps and the overlay. The package definitions are plain callPackage files in ../pkgs.
# One nixpkgs instance (with our overlay) is shared by every perSystem part (packages, dev shell,
# formatter): each extra `import nixpkgs` is more evaluation time on every command.
{ inputs, self, ... }:
{
  flake.overlays.default = import ../pkgs/overlay.nix inputs;

  perSystem =
    { system, pkgs, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
        config.allowUnfree = true;
      };

      packages = {
        inherit (pkgs)
          nyaa-si
          localsend-cli
          matugen
          ;
      };

      apps = {
        nyaa-si = {
          type = "app";
          program = "${pkgs.nyaa-si}/bin/nyaa-si";
          meta.description = "nyaa.si TUI explorer and BitTorrent client";
        };
      };
    };
}
