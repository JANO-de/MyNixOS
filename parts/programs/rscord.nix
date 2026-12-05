# rscord: native Discord client (own flake in ~/Proyectos/rscord).
{ inputs, ... }:
{
  flake.nixosModules.programs-rscord = {
    imports = [ inputs.rscord.nixosModules.default ];
    programs.rscord.enable = true;
  };
}
