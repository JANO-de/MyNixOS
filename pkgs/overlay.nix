# Overlay: our own packages, available as pkgs.<name> on every host.
inputs: final: _prev: {
  nyaa-si = final.callPackage ./nyaa-si { src = inputs.nyaa-si-src; };
  sigma-file-manager = final.callPackage ./sigma-file-manager { };
  localsend-cli = final.callPackage ./localsend-cli { };
  matugen = final.callPackage ./matugen { };
}
