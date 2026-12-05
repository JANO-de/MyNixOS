# Sigma File Manager: upstream AppImage wrapped with appimageTools, with desktop entry and icon.
{ appimageTools, fetchurl }:
let
  pname = "sigma-file-manager";
  version = "2.3.0";

  src = fetchurl {
    url = "https://github.com/aleksey-hoffman/sigma-file-manager/releases/download/v2.3.0/Sigma-File-Manager-2.3.0-linux.AppImage";
    hash = "sha256-h8RsK8qGDa/vZnenVRvZVpCiK/mZJRwy8aLjZo7If8c=";
  };

  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${contents}/*.desktop -t $out/share/applications
    sed -i 's|^Exec=.*|Exec=${pname} %U|' $out/share/applications/*.desktop
    if [ -d ${contents}/usr/share/icons ]; then
      cp -r ${contents}/usr/share/icons $out/share/
    fi
  '';

  meta.mainProgram = pname;
}
