# Laptop: Intel + NVIDIA (PRIME offload), stock kernel (CachyOS: modules.hardware.cachyos.enable, off).
# niri + Noctalia.
{ self, ... }:
{
  flake.nixosModules.host-laptop =
    { pkgs, ... }:

    {

      networking.hostName = "laptop";

      modules.hardware.enable = true;
      modules.hardware.nvidia.enable = true;
      modules.services.enable = true;
      modules.services.qmk.enable = true;
      modules.services.virtualbox.enable = true;
      modules.services.tailscale.enable = true;
      modules.theme.enable = true;
      modules.gaming.all = true;
      modules.programs.enable = true;
      modules.desktop.enable = true;
      modules.desktop.compositor = "niri";
      modules.desktop.shell = "noctalia";

      # Deskflow: this machine serves the keyboard/mouse; desktop joins.
      modules.programs.deskflow.role = "server";

      # Without this, custom substituters (e.g. from a flake's nixConfig) are
      # silently ignored for this user's builds, and the daemon just rebuilds from
      # source.
      nix.settings.trusted-users = [
        "root"
        "jano"
      ];

      programs.nyaa-si.enable = true;
      networking.firewall.allowedTCPPorts = [ 24800 ];

      # Hybrid graphics (Intel iGPU + RTX 3050): PRIME offload.
      hardware.nvidia.prime = {
        offload.enable = true;
        offload.enableOffloadCmd = true;
        intelBusId = "PCI:0:2:0";
        nvidiaBusId = "PCI:1:0:0";
      };

      modules.artcraft.enable = true;
      modules.desktop.dotfiles.enable = true;

      #Required
      environment.systemPackages = [ pkgs.xwayland-satellite ];
      system.stateVersion = "26.05";
    };

  flake.nixosConfigurations.laptop = self.lib.mkHost {
    modules = [
      "host-laptop"

      ../../hosts/laptop/hardware-configuration.nix
    ]
    ++ self.lib.commonModules
    ++ [ "theme-stylix" ];
  };
}
