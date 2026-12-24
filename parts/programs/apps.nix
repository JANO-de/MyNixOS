# Everyday apps: browser, chat, password manager, VPN.
_: {
  flake.nixosModules.programs-apps =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.modules.programs.apps;
      system = pkgs.stdenv.hostPlatform.system;
    in
    {
      options.modules.programs.apps.enable =
        lib.mkEnableOption "everyday apps (Zen, Vesktop, Bazaar, Bitwarden, Serein, Viu)";

      config = lib.mkIf cfg.enable {
        environment.systemPackages = with pkgs; [
          moonlight-qt
          #inputs.zen-browser.packages.${system}.default
          librewolf
          obsidian
          android-tools
          inputs.nixpkgs-unstable.legacyPackages.${system}.vesktop
          inputs.serein.packages.${pkgs.stdenv.hostPlatform.system}.default
          inputs.opencode-desktop.packages.${system}.default
          opencode
          strawberry
          parabolic
          inputs.zapfast.packages.${system}.default
          bazaar
          bitwarden-cli
          inputs.viu.packages.${system}.default
          stirling-pdf-desktop
        ];
      };
    };
}
