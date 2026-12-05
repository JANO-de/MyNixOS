# Lean profile: CLI essentials + ffmpeg/yt-dlp + zathura + deskflow (all hosts).
_: {
  flake.nixosModules.programs-lean =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.programs;
    in
    lib.mkIf cfg.enable {
      environment.systemPackages = with pkgs; [
        neovim
        gcc
        tree-sitter
        nodejs
        nil
        nixfmt
        bash-language-server
        shellcheck
        shfmt
        statix
        deadnix
        lazygit
        git
        wget
        curl
        jq
        starship
        eza
        bat
        ripgrep
        fd
        zoxide
        btop
        fzf

        # network + system CLI basics
        rsync
        lsof
        psmisc # killall, fuser, pstree
        pciutils # lspci
        usbutils # lsusb
        file
        appimage-run
        ffmpeg
        yt-dlp

        deskflow

        (zathura.override {
          plugins = with zathuraPkgs; [
            zathura_pdf_mupdf
            zathura_pdf_poppler
          ];
        })
      ];
    };
}
