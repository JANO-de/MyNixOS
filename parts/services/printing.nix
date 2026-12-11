# Printing: CUPS plus Avahi so network printers (driverless IPP) are discovered.
_: {
  flake.nixosModules.services-printing =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    {
      config = lib.mkIf config.modules.services.enable {
        services.printing.enable = true;
        services.printing.browsed.enable = false;
        services.ipp-usb.enable = true;
        services.avahi = {
          enable = true;
          nssmdns4 = true;
          openFirewall = true;
        };

        hardware.printers = {
          ensurePrinters = [
            {
              name = "Brother_HL-L3220CW";
              description = "Brother HL-L3220CW";
              deviceUri = "ipp://192.168.0.111:631/ipp/print";
              model = "everywhere";
              ppdOptions.PageSize = "A4";
            }
          ];
          ensureDefaultPrinter = "Brother_HL-L3220CW";
        };

        # Wait for the network and cups, then give the printer a moment to wake up
        # before trying to connect during activation.
        systemd.services.ensure-printers = {
          after = [
            "network-online.target"
            "cups.service"
          ];
          wants = [ "network-online.target" ];
          preStart = "${pkgs.coreutils}/bin/sleep 5";
        };
      };
    };
}
