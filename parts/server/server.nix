# modules.server.enable turns on every home-server service. Tailscale is NOT
# included (laptop uses it too): enable modules.services.tailscale on the host
# (the services open their ports on tailscale0 only).
_: {
  flake.nixosModules.server =
    { config, lib, ... }:

    {
      options.modules.server.enable = lib.mkEnableOption "all home-server services (media, dashboard)";

      config = lib.mkIf config.modules.server.enable {
        modules.services = {
          jellyfin.enable = lib.mkDefault true;
          mediaStack.enable = lib.mkDefault true;
          mediaTracker.enable = lib.mkDefault true;
          homepage.enable = lib.mkDefault true;
        };
      };
    };
}
