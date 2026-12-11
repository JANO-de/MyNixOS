_: {
  flake.nixosModules.programs-creamlinux =
    { pkgs, ... }:

    let
      creamlinux = import (pkgs.fetchFromGitHub {
        owner = "Novattz";
        repo = "creamlinux-installer";
        rev = "01bf6fb26121554ca8792b70c3caecb382de13f8";
        hash = "sha256-/e4cXMEQiR8mCn+QmKk700L6PFXLJ+YUw5Mn+FBj6xI=";
      }) { inherit pkgs; };
    in
    {
      environment.systemPackages = [ creamlinux ];
    };
}
