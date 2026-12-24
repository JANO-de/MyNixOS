# Flake entry point: inputs + flake-parts. Every .nix file under ./parts is a flake-parts module
# (loaded by import-tree): features, hosts, packages, dev tooling. Files or folders whose name
# starts with _ are skipped by import-tree.
{
  description = "MyNixOS: desktop and laptop";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    stylix = {
      url = "github:nix-community/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # --- desktop ---
    niri-flake = {
      url = "github:sodiboo/niri-flake/9ee3e13b60643448228353097880521658b2fe0e";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Not made to follow our nixpkgs (C++ shell tied to its own toolchain); kept on its own.
    noctalia.url = "github:noctalia-dev/noctalia";

    # --- apps ---
    # Must NOT follow our nixpkgs: it needs newer dbus-fast/ytmusicapi than nixos-26.05 ships.
    ytm-player.url = "github:peternaame-boop/ytm-player";
    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zapfast = {
      url = "github:crmne/zapfast";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    viu = {
      url = "github:viu-media/viu";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    serein = {
      url = "github:ViceVerse-cz/Serein";
    };
    #classwork.url = "git+file:///home/jano/Proyectos/Classwork";

    youtfast-src = {
      url = "github:bcosta19/youtfast/v0.14.0";
      flake = false;
    };
    # Not following our nixpkgs, so its binary cache matches.
    rustle-src = {
      url = "github:JarrarDoga/Rustle/v0.2.0";
      flake = false;
    };
    ytmrs = {
      url = "github:mghazalyh/ytmrs";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    sonora.url = "github:sonorahq/sonora/stable";

    # --- TUI apps: plain upstream sources, packaged in pkgs/<name> ---
    nyaa-si-src = {
      url = "https://codeberg.org/madLinux/nyaa-si/archive/v1.0.0.tar.gz";
      flake = false;
    };
    # --- hardware ---
    # CachyOS kernel (laptop). Release branch = CI-built and cached; do NOT
    # override its nixpkgs input. Pin to 7.2.8 build (avoid 7.3.0 compile).
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/b61eddd37538bf161f54929ae0a283d31df64cef";

    # --- gaming ---
    nix-gaming = {
      url = "github:fufexan/nix-gaming";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jovian = {
      url = "github:Jovian-Experiments/Jovian-NixOS/8f97d1dee8c0971b01cd6b17ccf913e8bb70f5d5";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Only used for a newer decky-loader package (see the gaming module).
    jovian-decky.url = "github:Jovian-Experiments/Jovian-NixOS";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:mightyiam/import-tree";

    # --- dev tooling ---
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opencode-desktop.url = "github:tomsch/opencode-desktop-nix";
  };

  outputs =
    inputs@{ flake-parts, import-tree, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [ (import-tree ./parts) ];
    };
}
