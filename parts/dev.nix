# Dev tooling: treefmt (nix fmt), formatting check, pre-commit hook, dev shell.
# Host builds are deliberately NOT flake checks: `nix flake check` would build both systems.
# `nix flake check --no-build` still evaluates both nixosConfigurations.
{ inputs, self, ... }:
{
  perSystem =
    { system, pkgs, ... }:
    let
      treefmt = inputs.treefmt-nix.lib.evalModule pkgs {
        projectRootFile = "flake.nix";
        programs.nixfmt.enable = true;
        programs.statix.enable = true;
        programs.deadnix.enable = true;
        settings.formatter.deadnix.options = [
          "--no-lambda-arg"
        ];
      };
      hooks = inputs.git-hooks.lib.${system}.run {
        src = self;
        hooks.treefmt = {
          enable = true;
          package = treefmt.config.build.wrapper;
        };
      };
    in
    {
      devShells.default = pkgs.mkShell {
        packages = [ treefmt.config.build.wrapper ];
        inherit (hooks) shellHook;
      };
      formatter = treefmt.config.build.wrapper;
      checks = {
        formatting = treefmt.config.build.check self;
        pre-commit = hooks;
      };
    };
}
