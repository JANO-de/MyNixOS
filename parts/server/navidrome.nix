# Navidrome: music server (Subsonic API), serves /mnt/storage/media/Music on :4533
_: {
  flake.nixosModules.server-navidrome = _: {
    services.navidrome = {
      enable = true;
      environmentFile = "/root/navidrome.env";
      group = "users"; # media is jano:users, 0775
      openFirewall = true;
      settings = {
        MusicFolder = "/mnt/storage/media/Music";
        Address = "0.0.0.0";
        Port = 4533;
      };
    };
  };
}
