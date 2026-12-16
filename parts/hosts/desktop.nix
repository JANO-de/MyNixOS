# Desktop PC: AMD + NVIDIA (GTX 1060). niri + Noctalia.
{ self, ... }:
{
  flake.nixosModules.host-desktop =
    _:

    {

      networking.hostName = "desktop";

      modules.hardware.enable = true;
      modules.hardware.nvidia.enable = true;
      modules.hardware.openrgb.enable = true;
      modules.services.enable = true;
      modules.services.qmk.enable = true;
      modules.services.smartd.enable = true;
      modules.services.virtualbox.enable = true;
      modules.services.tailscale.enable = true;
      modules.server.enable = true; # all home-server services (tailscale stays separate)
      modules.theme.enable = true;
      modules.gaming.all = true;
      modules.gaming.decky = true;
      modules.programs.enable = true;
      modules.desktop.enable = true;
      modules.desktop.compositor = "niri";
      modules.desktop.shell = "noctalia";
      services.upower.enable = true; # battery service

      # RimWorld with ~1500 mods can fill the 16 GiB of RAM and freeze the whole PC.
      # earlyoom kills the biggest process first (the game) instead of letting the system lock up.
      services.earlyoom = {
        enable = true;
        freeMemThreshold = 5; # % of RAM free
        freeSwapThreshold = 10; # % of swap free
        enableNotifications = true;
        extraArgs = [
          "--prefer"
          "(^|/)(RimWorldLinux|RimWorldWin64\\.exe)$"
          "--avoid"
          "(^|/)(niri|noctalia|systemd|sshd|dockerd|tailscaled|jellyfin|qbittorrent-nox)$"
        ];
      };

      # Without this, custom substituters (e.g. from a flake's nixConfig) are
      # silently ignored for this user's builds, and the daemon just rebuilds from
      # source.
      nix.settings.trusted-users = [
        "root"
        "jano"
      ];

      # Internal data drives (ext4). "nofail" keeps boot snappy if one is missing,
      # "noatime" avoids needless write traffic.
      fileSystems."/mnt/ssd" = {
        device = "/dev/disk/by-uuid/949f3a95-eae7-4068-a57a-ff0d695142e1";
        fsType = "ext4";
        options = [
          "nofail"
          "noatime"
        ];
      };

      # Second NVMe (WD 232GB, btrfs): dedicated games drive.
      fileSystems."/mnt/games" = {
        device = "/dev/disk/by-uuid/60450cb4-ac8c-4cb3-b8b3-aceb05851d94";
        fsType = "btrfs";
        options = [
          "nofail"
          "noatime"
        ];
      };

      programs.nyaa-si.enable = true;
      programs.ytm-player.enable = true;
      programs.ytui.enable = true;

      modules.desktop.dotfiles.enable = true;

      system.stateVersion = "26.05";
    };

  flake.nixosConfigurations.desktop = self.lib.mkHost {
    modules = [
      "host-desktop"
      "server-ntfy"
      "services-ntfy-alerts"
      "theme-stylix"
      "server-adguard"
      "programs-music-dl"
      "programs-creamlinux"
      "programs-rscord"
      "server-music-autotag"
      "services-backup"
      "services-scrub"
      "server-navidrome"
      ../../hosts/desktop/hardware-configuration.nix
    ]
    ++ self.lib.commonModules;
  };
}
