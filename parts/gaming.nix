# Gaming: steam + gamescope, gamemode, and the `all` bundle.
{ inputs, ... }: {
  flake.nixosModules.gaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.gaming;
    in
    {
      options.modules.gaming = {
        all = lib.mkEnableOption "every gaming module (steam, gamemode)";
        steam = lib.mkEnableOption "Steam";
        gamemode = lib.mkEnableOption "GameMode";
        vintagestory = lib.mkEnableOption "Vintage Story";
        decky = lib.mkEnableOption "Decky Loader (Steam plugin loader, for CSS Loader themes)";
      };

      config = lib.mkMerge [
        # Bundle: members use mkDefault, so a host can still turn one off.
        (lib.mkIf cfg.all {
          modules.gaming.steam = lib.mkDefault true;
          modules.gaming.gamemode = lib.mkDefault true;
        })

        (lib.mkIf cfg.vintagestory {
          environment.systemPackages = [ pkgs.vintagestory ];
        })

        (lib.mkIf cfg.gamemode {
          programs.gamemode.enable = true;
          users.users.jano.extraGroups = [ "gamemode" ];
        })

        (lib.mkIf cfg.decky {
          nixpkgs.config.permittedInsecurePackages = [ "pnpm-9.15.9" ];
          jovian.decky-loader = {
            enable = true;
            user = "jano";
            package =
              (import inputs.jovian-decky.inputs.nixpkgs {
                inherit (pkgs.stdenv.hostPlatform) system;
                overlays = [ inputs.jovian-decky.overlays.default ];
              }).jovianPackages.decky-loader;
            extraPackages = [ pkgs.python3 ];
          };
        })

        (lib.mkIf cfg.steam {
          programs.steam = {
            enable = true;
            package = pkgs.steam.override {
              platformArgs = "";
              # Pressure-vessel (el contenedor interno de Steam) oculta
              # /var/lib/decky-loader. Esta variable expone la carpeta de packs
              # de Audio Loader para que steamui/sounds_custom resuelva.
              extraEnv = {
                PRESSURE_VESSEL_FILESYSTEMS_RO = "/var/lib/decky-loader/sounds";
              };
            };
            remotePlay.openFirewall = true;
            localNetworkGameTransfers.openFirewall = true;
            gamescopeSession.enable = true;
            platformOptimizations.enable = true;
          };
          programs.gamescope = {
            enable = true;
            capSysNice = false;
          };
          hardware.graphics.enable32Bit = true;
          nix.settings = {
            substituters = [ "https://nix-gaming.cachix.org" ];
            trusted-public-keys = [ "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4=" ];
          };
          environment.systemPackages = [
            pkgs.xwayland-satellite
            pkgs.vulkan-tools
            (lib.hiPrio (
              pkgs.makeDesktopItem {
                name = "steam";
                desktopName = "Steam Big Picture";
                comment = "Steam en modo Big Picture";
                exec = "steam -gamepadui %U";
                icon = "steam";
                categories = [
                  "Network"
                  "FileTransfer"
                  "Game"
                ];
                mimeTypes = [
                  "x-scheme-handler/steam"
                  "x-scheme-handler/steamlink"
                ];
              }
            ))
          ];
        })
      ];
    };
}
