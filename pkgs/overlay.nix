# Overlay: our own packages, available as pkgs.<name> on every host.
inputs: final: _prev: {
  nyaa-si = final.callPackage ./nyaa-si { src = inputs.nyaa-si-src; };
  sigma-file-manager = final.callPackage ./sigma-file-manager { };
  localsend-cli = final.callPackage ./localsend-cli { };
  matugen = final.callPackage ./matugen { };
  # nixpkgs 26.05 ships 1.22.7; bump to the 1.22.8 client already downloaded.
  vintagestory = _prev.vintagestory.overrideAttrs (_: {
    version = "1.22.8";
    src = final.fetchurl {
      url = "https://cdn.vintagestory.at/gamefiles/stable/vs_client_linux-x64_1.22.8.tar.gz";
      hash = "sha256-4yehpQ5ltdhdHH962NjdvogcnBuTTvCrJPoLXga1IDY=";
    };
  });
}
