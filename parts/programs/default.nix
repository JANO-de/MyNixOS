# Program sets: modules.programs.enable and .profile
# Each program is its own module in this folder.
_: {
  flake.nixosModules.programs =
    {
      lib,
      ...
    }:

    {
      options.modules.programs = {
        enable = lib.mkEnableOption "the program sets (lean/full profile)";

        profile = lib.mkOption {
          type = lib.types.enum [
            "full"
            "lean"
          ];
          default = "full";
          description = "Which program set this host gets. 'lean' is for low-RAM / small-disk machines.";
        };
      };
    };
}
