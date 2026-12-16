
## flake.nix
```nix
# Flake entry point: inputs + flake-parts. Every .nix file under ./parts is a flake-parts module
# (loaded by import-tree): features, hosts, packages, dev tooling. Files or folders whose name
# starts with _ are skipped by import-tree.
{
  description = "MyNixOS: desktop and laptop";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.05";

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
    viu = {
      url = "github:viu-media/viu";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    serein = {
      url = "github:ViceVerse-cz/Serein";
    };
    #classwork.url = "git+file:///home/jano/Proyectos/Classwork";

    # --- TUI apps: plain upstream sources, packaged in pkgs/<name> ---
    nyaa-si-src = {
      url = "https://codeberg.org/madLinux/nyaa-si/archive/v1.0.0.tar.gz";
      flake = false;
    };
    rscord = {
      url = "path:/home/jano/Proyectos/rscord";
      inputs.nixpkgs.follows = "nixpkgs";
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
  };

  outputs =
    inputs@{ flake-parts, import-tree, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [ (import-tree ./parts) ];
    };
}

```

## hosts/desktop/hardware-configuration.nix
```nix
{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usbhid"
    "usb_storage"
    "sd_mod"
    "sdhci_pci"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.kernelParams = [ "memmap=32K$0x39a908000" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/9d7589c9-cff6-439b-9325-f0fc6b2eedb9";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/9D24-6A1B";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems."/mnt/storage" = {
    device = "/dev/disk/by-label/storage";
    fsType = "btrfs";
    options = [
      "noatime"
      "nofail"
    ];
  };

  swapDevices = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}

```

## hosts/laptop/xampp.nix
```nix
# XAMPP workbench (/opt/lampp): laptop only (imported by hosts/laptop).
{
  lib,
  pkgs,
  ...
}:

let
  # Small desktop "control panel" (like the Windows XAMPP panel) built on
  # zenity. Drives the per-service systemd units below, so privileged
  # operations go through polkit (password prompt) instead of needing sudo.
  xamppPanel = pkgs.runCommand "xampp-panel" { } ''
        mkdir -p $out/bin $out/share/applications

        cat > $out/bin/xampp-panel <<'EOF'
    #!/usr/bin/env bash
    export PATH="${pkgs.zenity}/bin:${pkgs.systemd}/bin:${pkgs.xdg-utils}/bin:${pkgs.coreutils}/bin:${pkgs.gnused}/bin:${pkgs.gnugrep}/bin:/run/current-system/sw/bin:/bin:/usr/bin:/usr/sbin:/usr/local/bin"

    while true; do
      A=$(systemctl is-active xampp-apache 2>/dev/null || echo stopped)
      M=$(systemctl is-active xampp-mysql 2>/dev/null || echo stopped)
      P=$(systemctl is-active xampp-proftpd 2>/dev/null || echo stopped)
      [ "$A" = active ] && A="RUNNING" || A="STOPPED"
      [ "$M" = active ] && M="RUNNING" || M="STOPPED"
      [ "$P" = active ] && P="RUNNING" || P="STOPPED"

      pick=$(zenity --list --title "XAMPP Control Panel" \
        --text "Apache / MySQL / ProFTPD - XAMPP 8.2.12" \
        --column "Item" --column "Status" --column "Details" --separator=$'\t' --hide-header \
        "apache" "$A" "ports 80 / 443 - http://localhost" \
        "mysql" "$M" "port 3306" \
        "proftpd" "$P" "port 21 (FTP)" \
        "phpmyadmin" "-" "manage MySQL in the browser" \
        "dashboard" "-" "XAMPP welcome page" \
        "htdocs" "-" "webroot folder (/opt/lampp/htdocs)" \
        --width 620 --height 300)
      rc=$?
      [ $rc -ne 0 ] && exit 0

      case $pick in
        apache)
          a=$(zenity --list --title "Apache" --column "Action" \
            "Start" "Stop" "Restart" "Open http://localhost" --width 240 --height 300) || exit 0
          case $a in
            Start)   systemctl start   xampp-apache ;;
            Stop)    systemctl stop    xampp-apache ;;
            Restart) systemctl restart xampp-apache ;;
            Open*)   xdg-open http://localhost ;;
          esac ;;
        mysql)
          a=$(zenity --list --title "MySQL" --column "Action" \
            "Start" "Stop" "Restart" "Open phpMyAdmin" --width 240 --height 300) || exit 0
          case $a in
            Start)   systemctl start   xampp-mysql ;;
            Stop)    systemctl stop    xampp-mysql ;;
            Restart) systemctl restart xampp-mysql ;;
            Open*)   xdg-open http://localhost/phpmyadmin ;;
          esac ;;
        proftpd)
          a=$(zenity --list --title "ProFTPD" --column "Action" \
            "Start" "Stop" "Restart" --width 240 --height 250) || exit 0
          case $a in
            Start)   systemctl start   xampp-proftpd ;;
            Stop)    systemctl stop    xampp-proftpd ;;
            Restart) systemctl restart xampp-proftpd ;;
          esac ;;
        phpmyadmin) xdg-open http://localhost/phpmyadmin ;;
        dashboard)  xdg-open http://localhost/dashboard ;;
        htdocs)     xdg-open /opt/lampp/htdocs ;;
      esac
      sleep 1
    done
    EOF
        chmod +x $out/bin/xampp-panel

        cat > $out/share/applications/xampp-panel.desktop <<EOF
    [Desktop Entry]
    Type=Application
    Name=XAMPP Control Panel
    Comment=Control Apache, MySQL and ProFTPD
    Exec=$out/bin/xampp-panel
    Icon=applications-internet
    Terminal=false
    Categories=Development;WebDevelopment;System;
    EOF
  '';
in

{
  config = {
    # XAMPP 8.2.12 installed at /opt/lampp (class workbench). NixOS has no
    # classic FHS: XAMPP's binaries expect glibc + friends under /lib64 and its
    # control scripts hard-code PATH=/sbin:/usr/sbin:/bin:/usr/bin (e.g. mysql.server
    # line 114). We provide a minimal FHS compat layer through activation scripts
    # (survives rebuilds) plus the system users XAMPP's configs reference.

    users.users.daemon = {
      uid = 1;
      group = "daemon";
      isSystemUser = true;
      description = "daemon";
      shell = "/run/current-system/sw/bin/nologin";
    };
    users.groups.daemon = {
      gid = 5;
    };

    users.users.mysql = {
      uid = 84;
      group = "mysql";
      isSystemUser = true;
      description = "MySQL server user (XAMPP)";
      shell = "/run/current-system/sw/bin/nologin";
    };
    users.groups.mysql = {
      gid = 84;
    };

    # NixOS 24.11+ replaces glibc's ld-linux with a stub that refuses to exec
    # generic FHS binaries unless nix-ld is enabled; it forwards to a real
    # loader then. Required for anything in /opt/lampp.
    programs.nix-ld = {
      enable = true;
      libraries = with pkgs; [
        glibc.out
        stdenv.cc.cc.lib
        gcc.cc.lib
      ];
    };

    system.activationScripts.xamppFhs = lib.stringAfter [ "users" ] ''
      mkdir -p /bin /lib64 /sbin /usr/sbin /usr/bin /usr/local/bin

      ln -sfn ${pkgs.bash}/bin/bash /bin/bash
      ln -sfn ${pkgs.bash}/bin/bash /bin/sh
      ln -sfn ${pkgs.bash}/bin/bash /sbin/nologin

      # glibc + toolchain compat for the prebuilt /opt/lampp binaries.
      for l in ${pkgs.glibc.out}/lib/lib*.so* ${pkgs.glibc.out}/lib/ld-linux-x86-64.so.2; do
        ln -sfn "$l" /lib64/"$(basename "$l")"
      done
      ln -sfn ${pkgs.stdenv.cc.cc.lib}/lib/libstdc++.so.6 /lib64/libstdc++.so.6
      ln -sfn ${pkgs.stdenv.cc.cc.lib}/lib/libgcc_s.so.1 /lib64/libgcc_s.so.1

      # userland tools XAMPP control scripts rely on (they never see the Nix
      # store on PATH). Wholesale symlinking mirrors a real FHS distribution.
      for b in ${pkgs.coreutils}/bin/* ${pkgs.gnused}/bin/* ${pkgs.gnugrep}/bin/* \
               ${pkgs.findutils}/bin/* ${pkgs.diffutils}/bin/* ${pkgs.gzip}/bin/* \
               ${pkgs.gnutar}/bin/* ${pkgs.gawk}/bin/* ${pkgs.procps}/bin/* \
               ${pkgs.net-tools}/bin/* ${pkgs.bc}/bin/*; do
        [ -f "$b" ] && ln -sfn "$b" /bin/"$(basename "$b")" || true
      done
      ln -sfn ${pkgs.glibc.bin}/bin/getent /usr/bin/getent

      # Data owned by the users declared above.
      chown -R mysql:mysql /opt/lampp/var/mysql 2>/dev/null || true
      chown -R jano:users /opt/lampp/htdocs 2>/dev/null || true
      chown daemon:daemon /opt/lampp/temp 2>/dev/null || true
      chmod 770 /opt/lampp/temp 2>/dev/null || true
    '';

    # Per-service units so the control panel can manage each daemon via
    # systemctl (polkit prompts for jano's password). mysqld is stopped with
    # mysqladmin because mysql.server's SIGTERM path is defeated by mysqld_safe
    # crash-protection restarting the daemon.
    systemd.services.xampp-apache = {
      description = "XAMPP Apache";
      after = [ "network.target" ];
      wants = [ "xampp-mysql.service" ];
      environment.PATH = lib.mkForce "/run/current-system/sw/bin:/bin:/usr/bin:/usr/sbin:/usr/local/bin:/sbin";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "/bin/sh /opt/lampp/xampp startapache";
        ExecStop = "/bin/sh /opt/lampp/xampp stopapache";
      };
    };

    systemd.services.xampp-mysql = {
      description = "XAMPP MariaDB";
      after = [ "network.target" ];
      environment.PATH = lib.mkForce "/run/current-system/sw/bin:/bin:/usr/bin:/usr/sbin:/usr/local/bin:/sbin";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "/bin/sh /opt/lampp/xampp startmysql";
        ExecStop = "/opt/lampp/bin/mysqladmin -u root shutdown";
      };
    };

    systemd.services.xampp-proftpd = {
      description = "XAMPP ProFTPD";
      after = [ "network.target" ];
      environment.PATH = lib.mkForce "/run/current-system/sw/bin:/bin:/usr/bin:/usr/sbin:/usr/local/bin:/sbin";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "/bin/sh /opt/lampp/xampp startftp";
        ExecStop = "/bin/sh /opt/lampp/xampp stopftp";
      };
    };

    systemd.targets.xampp = {
      description = "XAMPP (Apache + MySQL + ProFTPD)";
      wants = [
        "xampp-apache.service"
        "xampp-mysql.service"
        "xampp-proftpd.service"
      ];
      wantedBy = [ "multi-user.target" ];
    };

    environment.systemPackages = [
      xamppPanel
      pkgs.zenity
      pkgs.xdg-utils
    ];
  };
}

```

## hosts/laptop/hardware-configuration.nix
```nix
# Do not modify this file!  It was generated by ‘nixos-generate-config’
# and may be overwritten by future invocations.  Please make changes
# to /etc/nixos/configuration.nix instead.
{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "vmd"
    "nvme"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [
    "kvm-intel"
    "mt7921e"
  ];
  boot.extraModprobeConfig = ''
    options mt7921e disable_aspm=1
  '';
  boot.extraModulePackages = [ ];
  boot.kernelParams = [ "pcie_aspm=off" ];
  # boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest;

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/1188c698-d8a5-463b-9f4a-fd15a3ccfd03";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/FF1A-290E";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  swapDevices = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}

```

## parts/server/kavita.nix
```nix
# Kavita: reader/server for the Books folder (ebooks, PDFs, comics, manga).
# Reachable over Tailscale (http :5000, https :15000 via caddy.nix).
_: {
  flake.nixosModules.server-kavita =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.kavita;
      tokenFile = "/var/lib/kavita-token";
    in
    {
      options.modules.services.kavita = {
        enable = lib.mkEnableOption "Kavita book, comic and manga server";

        port = lib.mkOption {
          type = lib.types.port;
          default = 5000;
          description = "HTTP port Kavita listens on.";
        };
      };

      config = lib.mkIf cfg.enable {
        services.kavita = {
          enable = true;
          tokenKeyFile = tokenFile;
          settings.Port = cfg.port;
        };

        # Kavita needs a random signing key on disk. Create it once, outside the repo.
        systemd.services.kavita-token = {
          description = "Generate the Kavita token key";
          requiredBy = [ "kavita.service" ];
          before = [ "kavita.service" ];
          serviceConfig.Type = "oneshot";
          script = ''
            if [ ! -s ${tokenFile} ]; then
              ${pkgs.openssl}/bin/openssl rand -base64 96 | tr -d '\n' > ${tokenFile}
            fi
            chown kavita:kavita ${tokenFile}
            chmod 600 ${tokenFile}
          '';
        };

        # Read the library (/mnt/storage/media/Books is jano:users, 0775).
        users.users.kavita.extraGroups = [ "users" ];

        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ cfg.port ];
      };
    };
}

```

## parts/server/homepage.nix
```nix
# Homepage: one dashboard listing the services hosted on this machine.
# Widget secrets (API keys) live in /var/lib/homepage-secrets.env, NOT in the repo.
_: {
  flake.nixosModules.server-homepage =
    { config, lib, ... }:

    let
      cfg = config.modules.services.homepage;
      host = "desktop.tailc8366c.ts.net";
      local = "http://localhost";
      secretsFile = "/var/lib/homepage-secrets.env";
      # Not 8080: Steam's CEF debugger (used by Decky Loader) needs that port.
      port = 8082;

      # Weather widget coordinates: change to your city.
      latitude = 36.13;
      longitude = -5.45;

      # Link + live status dot for a service.
      svc = name: attrs: { ${name} = attrs; };
    in
    {
      options.modules.services.homepage.enable =
        lib.mkEnableOption "Homepage dashboard on :${toString port} (reachable over Tailscale)";

      config = lib.mkIf cfg.enable {
        services.homepage-dashboard = {
          enable = true;
          listenPort = port;
          # Homepage rejects requests whose Host header isn't listed here.
          allowedHosts = "${host},${host}:${toString port},localhost:${toString port},127.0.0.1:${toString port},dash.home.arpa";
          environmentFiles = [ secretsFile ];

          # Gradient only shows if the background image can't load (offline).
          customCSS = ''
            body {
              background: linear-gradient(160deg, #1c1c1f 0%, #0f0f11 100%) fixed;
            }
          '';

          settings = {
            title = "Desktop";
            headerStyle = "boxedWidgets"; # clean | boxed | underlined | boxedWidgets
            theme = "dark";
            color = "slate"; # neutral; try zinc, stone, neutral or gray
            cardBlur = "xl"; # sm | md | lg | xl
            background = {
              image = "https://images.unsplash.com/photo-1502790671504-542ad42d5189?w=2560&auto=format&fit=crop&q=80";
              blur = "sm";
              saturate = 100;
              brightness = 50;
              opacity = 100;
            };
            target = "_blank";
            statusStyle = "dot"; # dot | basic
            showStats = true;
            useEqualHeights = true;
            hideVersion = true;
            iconStyle = "theme";
            fiveColumns = false;
            quicklaunch = {
              searchDescriptions = true;
              hideInternetSearch = false;
              showSearchSuggestions = true;
            };
            layout = {
              "Media" = {
                header = true;
                style = "row";
                columns = 2;
                icon = "mdi-play-circle-outline";
              };
              "Automation" = {
                header = true;
                style = "row";
                columns = 4;
                icon = "mdi-robot-outline";
              };
              "AI" = {
                header = true;
                style = "row";
                columns = 2;
                icon = "mdi-brain";
              };
              "System" = {
                header = true;
                style = "row";
                columns = 2;
                icon = "mdi-server";
              };
              "Dev" = {
                header = true;
                style = "row";
                columns = 4;
                icon = "mdi-code-braces";
              };
            };
          };

          services = [
            {
              "Media" = [
                (svc "Jellyfin" {
                  href = "http://jellyfin.home.arpa";
                  description = "Watch movies, shows and music";
                  icon = "jellyfin.png";
                  siteMonitor = "${local}:8096";
                  widget = {
                    type = "jellyfin";
                    url = "${local}:8096";
                    key = "{{HOMEPAGE_VAR_JELLYFIN_KEY}}";
                    enableBlocks = true;
                    enableNowPlaying = true;
                    enableUser = true;
                    showEpisodeNumber = true;
                  };
                })
                (svc "Jellyseerr" {
                  href = "http://seerr.home.arpa";
                  description = "Request movies and shows";
                  icon = "jellyseerr.png";
                  siteMonitor = "${local}:5055";
                  widget = {
                    type = "jellyseerr";
                    url = "${local}:5055";
                    key = "{{HOMEPAGE_VAR_JELLYSEERR_KEY}}";
                  };
                })
                (svc "FreshRSS" {
                  href = "https://${host}:18087";
                  description = "RSS reader";
                  icon = "freshrss.png";
                  siteMonitor = "https://${host}:18087";
                })
                (svc "Kapowarr" {
                  href = "https://${host}:15656";
                  description = "Comics downloader";
                  icon = "kapowarr.png";
                  siteMonitor = "${local}:5656";
                })
                (svc "Shelfmark" {
                  href = "https://${host}:18084";
                  description = "Search and download books";
                  icon = "shelfmark.png";
                  siteMonitor = "${local}:8084";
                })
                (svc "Kavita" {
                  href = "http://kavita.home.arpa";
                  description = "Books, comics and manga";
                  icon = "kavita.png";
                  siteMonitor = "${local}:5000";
                })
                (svc "Navidrome" {
                  href = "http://navidrome.home.arpa";
                  description = "Music streaming (Subsonic)";
                  icon = "navidrome.png";
                  siteMonitor = "${local}:4533";
                })
              ];
            }
            {
              "Automation" = [
                (svc "Sonarr" {
                  href = "http://100.116.102.50:8989";
                  description = "TV shows and anime";
                  icon = "sonarr.png";
                  siteMonitor = "${local}:8989";
                  widget = {
                    type = "sonarr";
                    url = "${local}:8989";
                    key = "{{HOMEPAGE_VAR_SONARR_KEY}}";
                    enableQueue = true;
                  };
                })
                (svc "Radarr" {
                  href = "http://100.116.102.50:7878";
                  description = "Movies";
                  icon = "radarr.png";
                  siteMonitor = "${local}:7878";
                  widget = {
                    type = "radarr";
                    url = "${local}:7878";
                    key = "{{HOMEPAGE_VAR_RADARR_KEY}}";
                    enableQueue = true;
                  };
                })
                (svc "Prowlarr" {
                  href = "http://100.116.102.50:9696";
                  description = "Indexers";
                  icon = "prowlarr.png";
                  siteMonitor = "${local}:9696";
                  widget = {
                    type = "prowlarr";
                    url = "${local}:9696";
                    key = "{{HOMEPAGE_VAR_PROWLARR_KEY}}";
                  };
                })
                (svc "Lidarr" {
                  href = "http://100.116.102.50:8686";
                  description = "Music";
                  icon = "lidarr.png";
                  siteMonitor = "${local}:8686";
                })
                (svc "Bazarr" {
                  href = "http://100.116.102.50:6767";
                  description = "Subtitles";
                  icon = "bazarr.png";
                  siteMonitor = "${local}:6767";
                })
                (svc "qBittorrent" {
                  href = "http://100.116.102.50:8112";
                  description = "Downloads";
                  icon = "qbittorrent.png";
                  siteMonitor = "${local}:8112";
                  widget = {
                    type = "qbittorrent";
                    url = "${local}:8112";
                    key = "{{HOMEPAGE_VAR_QBIT_KEY}}";
                  };
                })
                (svc "Calendar" {
                  description = "Upcoming episodes and movies";
                  icon = "mdi-calendar";
                  widget = {
                    type = "calendar";
                    firstDayInWeek = "monday";
                    view = "monthly";
                    maxEvents = 10;
                    integrations = [
                      {
                        type = "sonarr";
                        service_group = "Automation";
                        service_name = "Sonarr";
                      }
                      {
                        type = "radarr";
                        service_group = "Automation";
                        service_name = "Radarr";
                      }
                    ];
                  };
                })
              ];
            }
            {
              "System" = [
                (svc "Stirling PDF" {
                  href = "https://${host}:18085";
                  description = "PDF tools";
                  icon = "stirling-pdf.png";
                  siteMonitor = "${local}:8085";
                })
                (svc "IT-Tools" {
                  href = "https://${host}:18090";
                  description = "Developer toolbox";
                  icon = "it-tools.png";
                })
                (svc "Uptime Kuma" {
                  href = "http://uptime.home.arpa";
                  description = "Service monitoring and alerts";
                  icon = "uptime-kuma.png";
                  siteMonitor = "${local}:3001";
                })
                (svc "Vikunja" {
                  href = "http://todo.home.arpa";
                  description = "To-do lists and tasks";
                  icon = "vikunja.png";
                  siteMonitor = "${local}:3456";
                })
                (svc "Tailscale" {
                  href = "https://login.tailscale.com/admin/machines";
                  description = "Tailnet machines";
                  icon = "tailscale.png";
                })
              ];
            }
          ];

          bookmarks = [
            {
              "Dev" = [
                (svc "Stirling PDF" [
                  {
                    abbr = "SP";
                    href = "https://${host}:18085";
                  }
                ])
                (svc "GitHub" [
                  {
                    abbr = "GH";
                    href = "https://github.com";
                  }
                ])
                (svc "NixOS Search" [
                  {
                    abbr = "NS";
                    href = "https://search.nixos.org";
                  }
                ])
                (svc "Home Manager" [
                  {
                    abbr = "HM";
                    href = "https://home-manager-options.extranix.com";
                  }
                ])
                (svc "NixOS Wiki" [
                  {
                    abbr = "NW";
                    href = "https://wiki.nixos.org";
                  }
                ])
                (svc "Torrent Claw" [
                  {
                    abbr = "TC";
                    href = "https://torrentclaw.com/es";
                  }
                ])
              ];
            }
          ];

          widgets = [
            {
              greeting = {
                text_size = "xl";
                text = "Hello, jano";
              };
            }
            {
              datetime = {
                text_size = "xl";
                format = {
                  timeStyle = "short";
                  dateStyle = "medium";
                  hourCycle = "h23";
                };
              };
            }
            {
              resources = {
                label = "System";
                cpu = true;
                memory = true;
                cputemp = true;
                uptime = true;
                disk = "/";
              };
            }
            {
              resources = {
                label = "Storage";
                disk = "/mnt/storage";
              };
            }
            {
              openmeteo = {
                label = "Weather";
                inherit latitude longitude;
                units = "metric";
                cache = 10;
              };
            }
            {
              search = {
                provider = "duckduckgo";
                focus = false;
                showSearchSuggestions = true;
                target = "_blank";
              };
            }
          ];
        };

        # Secrets file must exist or the service won't start; create it empty if missing.
        systemd.tmpfiles.rules = [ "f ${secretsFile} 0600 root root -" ];

        # Dashboard reachable from the tailnet only.
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [
          port
        ];
      };
    };
}

```

## parts/server/adguard.nix
```nix
# ---------------------------------------------------------------------------
# TEMPORARY: local DNS for the home network (names like jellyfin.home.arpa).
# AdGuard Home was picked because it is the easiest to start with. It can be
# swapped for Pi-hole, Blocky, dnsmasq, Technitium or the router's own DNS later:
# all that matters is that "*.home.arpa" resolves to the server's LAN IP and that
# the router hands that server out as the DNS server. Caddy does the routing.
# ---------------------------------------------------------------------------
_: {
  flake.nixosModules.server-adguard =
    _:
    let
      serverIp = "192.168.0.114"; # replaced by deploy.sh; keep it static (DHCP reservation)
      domain = "home.arpa"; # reserved for home networks (RFC 8375); avoid .home / .local
    in
    {
      services.adguardhome = {
        enable = true;
        host = "0.0.0.0";
        port = 3030; # web UI: http://<server>:3030
        openFirewall = true; # opens the web UI port
        mutableSettings = true;
        settings = {
          dns = {
            # Bind to the LAN IP only, so it does not clash with systemd-resolved's
            # stub listener on 127.0.0.53:53.
            bind_hosts = [ serverIp ];
            port = 53;
            upstream_dns = [
              "1.1.1.1"
              "9.9.9.9"
            ];
            bootstrap_dns = [
              "1.1.1.1"
              "9.9.9.9"
            ];
          };
          # One wildcard: every *.home.arpa name points at this server, Caddy routes by name.
          filtering.rewrites = [
            {
              domain = "*.${domain}";
              answer = serverIp;
              enabled = true;
            }
          ];
        };
      };

      networking.firewall.allowedTCPPorts = [ 53 ];
      networking.firewall.allowedUDPPorts = [ 53 ];
    };
}

```

## parts/server/ntfy.nix
```nix
# ntfy: self-hosted push notifications, served on http://ntfy.home.arpa via caddy-lan.nix.
# Also reachable over Tailscale on :2586 so the phone app works away from home.
_: {
  flake.nixosModules.server-ntfy = _: {
    services.ntfy-sh = {
      enable = true;
      settings = {
        base-url = "http://ntfy.home.arpa";
        listen-http = ":2586";
        behind-proxy = true;
      };
    };

    networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 2586 ];
  };
}

```

## parts/server/openwa.nix
```nix
# Docker for OpenWA (WhatsApp API gateway). Compose app lives in ~/openwa.
_: {
  flake.nixosModules.server-openwa =
    { config, lib, ... }:
    let
      cfg = config.modules.services.openwa;
    in
    {
      options.modules.services.openwa.enable = lib.mkEnableOption "Docker for OpenWA";

      config = lib.mkIf cfg.enable {
        virtualisation.docker.enable = true;
        users.users.jano.extraGroups = [ "docker" ];
      };
    };
}

```

## parts/server/vikunja.nix
```nix
# Vikunja: self-hosted to-do app, served on http://todo.home.arpa via caddy-lan.nix.
# Homepage has no built-in to-do widget, so Homepage links to this app instead.
# SQLite by default, data in /var/lib/vikunja (worth adding to the restic paths).
_: {
  flake.nixosModules.server-vikunja = _: {
    services.vikunja = {
      enable = true;
      frontendScheme = "http";
      frontendHostname = "todo.home.arpa";
      port = 3456;
      settings.service.enableregistration = false;
    };
  };
}

```

## parts/server/it-tools.nix
```nix
# IT-Tools: static developer toolbox served by Caddy at https://\<host\>:18090 (tailnet only).
_: {
  flake.nixosModules.server-it-tools =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.itTools;
      host = "desktop.tailc8366c.ts.net";
      port = 18090;
    in
    {
      options.modules.services.itTools.enable = lib.mkEnableOption "IT-Tools";

      config = lib.mkIf cfg.enable {
        services.caddy.enable = true;
        services.caddy.virtualHosts."${host}:${toString port}".extraConfig = ''
          root * ${pkgs.it-tools}/lib
          try_files {path} /index.html
          file_server
        '';
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ port ];
      };
    };
}

```

## parts/server/caddy.nix
```nix
# Caddy: HTTPS in front of the apps that have their own login, tailnet only.
#   https://<host>/          -> Homepage
#   https://<host>:<port+10000> -> each app below (Jellyfin 8096 -> :18096)
# Certificates come from Tailscale (needs "HTTPS Certificates" enabled in the Tailscale
# admin console, DNS page). Sonarr/Radarr/Lidarr/Prowlarr/Bazarr/qBittorrent are NOT
# proxied: they trust requests from localhost, which would bypass their login.
_: {
  flake.nixosModules.server-caddy =
    { config, lib, ... }:

    let
      cfg = config.modules.services.caddy;
      host = "desktop.tailc8366c.ts.net";
      offset = 10000;

      apps = {
        jellyfin = 8096;
        seerr = 5055;
        kavita = 5000;
        uptime-kuma = 3001;
      };

      site = port: { extraConfig = "reverse_proxy 127.0.0.1:${toString port}"; };
    in
    {
      options.modules.services.caddy.enable =
        lib.mkEnableOption "Caddy HTTPS reverse proxy (tailnet only)";

      config = lib.mkIf cfg.enable {
        # Let Caddy fetch the *.ts.net certificate from tailscaled.
        services.tailscale.permitCertUid = "caddy";

        services.caddy = {
          enable = true;
          virtualHosts = {
            "${host}" = site 8080;
          }
          // lib.mapAttrs' (
            _: port: lib.nameValuePair "${host}:${toString (port + offset)}" (site port)
          ) apps;
        };

        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [
          80
          443
        ]
        ++ map (port: port + offset) (lib.attrValues apps);
      };
    };
}

```

## parts/server/music-autotag.nix
```nix
# Auto-tag new music: beets (MusicBrainz tags + cover art + genres) triggered by a
# recursive inotify watcher on the Music folder. Tags are written in place; files are
# never moved or renamed. Albums beets is not confident about are skipped (quiet mode).
_: {
  flake.nixosModules.server-music-autotag =
    { pkgs, ... }:
    let
      musicDir = "/mnt/storage/media/Music";
      beetsDir = "/var/lib/beets";

      beetsConfig = pkgs.writeText "beets-config.yaml" ''
        directory: ${musicDir}
        plugins: musicbrainz chroma fetchart embedart lastgenre
        import:
          copy: no
          move: no
          write: yes
          incremental: yes
          quiet: yes
          quiet_fallback: skip
          group_albums: yes
          log: ${beetsDir}/import.log
        match:
          strong_rec_thresh: 0.20
          max_rec:
            missing_tracks: strong
        fetchart:
          auto: yes
          minwidth: 500
        embedart:
          remove_art_file: yes
          auto: yes
        lastgenre:
          auto: yes
          source: album
      '';

      watcher = pkgs.writeShellApplication {
        name = "music-autotag";
        runtimeInputs = [
          pkgs.beets
          pkgs.chromaprint
          pkgs.inotify-tools
          pkgs.coreutils
        ];
        text = ''
          export BEETSDIR=${beetsDir}
          install -Dm644 ${beetsConfig} "$BEETSDIR/config.yaml"
          while true; do
            beet import -q "${musicDir}" || true
            # wait for a change (or re-check hourly), then let copies finish
            timeout 3600 inotifywait -r -q -e close_write -e moved_to -e create "${musicDir}" >/dev/null || true
            sleep 120
          done
        '';
      };
    in
    {
      environment.systemPackages = [ pkgs.beets ];

      systemd.services.music-autotag = {
        description = "Auto-tag new music with beets";
        wantedBy = [ "multi-user.target" ];
        unitConfig.RequiresMountsFor = musicDir;
        serviceConfig = {
          ExecStart = "${watcher}/bin/music-autotag";
          User = "jano";
          Group = "users";
          StateDirectory = "beets";
          Restart = "on-failure";
          RestartSec = 30;
          Nice = 10;
          IOSchedulingClass = "idle";
        };
      };
    };
}

```

## parts/server/jellyfin.nix
```nix
# Jellyfin: media server. Data, cache and the media library live on the
# "storage" dual-disk btrfs pool; NVENC/NVDEC transcode on the GTX 1060.
_: {
  flake.nixosModules.server-jellyfin =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.jellyfin;
      jf = config.services.jellyfin;
    in
    {
      options.modules.services.jellyfin = {
        enable = lib.mkEnableOption "Jellyfin media server (data + cache + media on /mnt/storage, NVENC on the NVIDIA GPU)";

        dataDir = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storage/jellyfin";
          description = "Jellyfin data, config and log directory.";
        };

        cacheDir = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storage/jellyfin/cache";
          description = "Jellyfin transcoding cache directory.";
        };

        mediaDir = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storage/media";
          description = "Directory holding the media library, readable by the Jellyfin user.";
        };
      };

      config = lib.mkIf cfg.enable {
        services.jellyfin = {
          enable = true;
          inherit (cfg) dataDir;
          inherit (cfg) cacheDir;
          openFirewall = true;

          hardwareAcceleration = {
            enable = true;
            type = "nvenc";
            device = "/dev/nvidia0";
          };

          # GTX 1060 (Pascal): H.264 + HEVC encode/decode, VP9 decode. No AV1.
          transcoding = {
            enableHardwareEncoding = true;
            hardwareDecodingCodecs = {
              h264 = true;
              hevc = true;
              vp9 = true;
            };
            hardwareEncodingCodecs.hevc = true;
          };
        };

        # systemd-tmpfiles refuses to create jellyfin-owned dirs below the
        # jano-owned /mnt/storage ("unsafe path transition"), so the upstream
        # tmpfiles rules only materialise dataDir; config/log/cache must be
        # created here, as the service user, before the upstream pre-start
        # copies encoding.xml into config/.
        systemd.services.jellyfin = {
          serviceConfig.ExecStartPre = lib.mkBefore [
            (pkgs.writeShellScript "jellyfin-dirs" ''
              install -d -m 700 -- '${jf.configDir}' '${jf.logDir}' '${jf.cacheDir}'
            '')
          ];
          serviceConfig = {
            # NVENC needs the other NVIDIA nodes too; the module only whitelists `device`.
            DeviceAllow = [
              "/dev/nvidiactl rw"
              "/dev/nvidia-uvm rw"
              "/dev/nvidia-uvm-tools rw"
              "/dev/nvidia-modeset rw"
            ];
            # The proprietary driver does not initialise inside the private user namespace.
            PrivateUsers = lib.mkForce false;
          };
        };

        # Jellyfin only reads the library; keep it owned by the normal user.
        systemd.tmpfiles.settings.jellyfinMedia = {
          "${cfg.mediaDir}"."d" = {
            mode = "0775";
            user = "jano";
            group = "users";
          };
        };
      };
    };
}

```

## parts/server/uptime-kuma.nix
```nix
# Uptime Kuma: pings/monitors your services and alerts you when one goes down.
# Listens on localhost only; reach it through Caddy at https://<tailnet-name>:13001.
_: {
  flake.nixosModules.server-uptime-kuma =
    { config, lib, ... }:

    let
      cfg = config.modules.services.uptimeKuma;
    in
    {
      options.modules.services.uptimeKuma.enable = lib.mkEnableOption "Uptime Kuma monitoring";

      config = lib.mkIf cfg.enable {
        services.uptime-kuma = {
          enable = true;
          settings = {
            HOST = "127.0.0.1";
            PORT = "3001";
          };
        };
      };
    };
}

```

## parts/server/freshrss.nix
```nix
# FreshRSS: RSS reader. Caddy vhost https://\<host\>:18087 (tailnet only).
# Login password: put it in /var/lib/freshrss-password (file is created empty, owned by freshrss).
_: {
  flake.nixosModules.server-freshrss =
    { config, lib, ... }:

    let
      cfg = config.modules.services.freshrss;
      host = "desktop.tailc8366c.ts.net";
      port = 18087;
    in
    {
      options.modules.services.freshrss.enable = lib.mkEnableOption "FreshRSS";

      config = lib.mkIf cfg.enable {
        services.freshrss = {
          enable = true;
          webserver = "caddy";
          virtualHost = "${host}:${toString port}";
          baseUrl = "https://${host}:${toString port}";
          authType = "form";
          defaultUser = "jano";
          passwordFile = "/var/lib/freshrss-password";
        };
        systemd.tmpfiles.rules = [ "f /var/lib/freshrss-password 0600 freshrss freshrss -" ];
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ port ];
      };
    };
}

```

## parts/server/navidrome.nix
```nix
# Navidrome: music server (Subsonic API), serves /mnt/storage/media/Music on :4533
_: {
  flake.nixosModules.server-navidrome = _: {
    services.navidrome = {
      enable = true;
      environmentFile = "/root/navidrome.env";
      group = "users"; # media is jano:users, 0775
      openFirewall = true; # remove if Caddy fronts it
      settings = {
        MusicFolder = "/mnt/storage/media/Music";
        Address = "0.0.0.0"; # use "127.0.0.1" behind Caddy
        Port = 4533;
      };
    };
  };
}

```

## parts/server/caddy-lan.nix
```nix
# LAN names for services that already sit behind Caddy (see caddy.nix): plain HTTP on :80.
# Pairs with adguard.nix, which resolves *.home.arpa to this server. TEMPORARY with it:
# if DNS moves to Pi-hole/Blocky/etc, only the "*.home.arpa -> server IP" record changes.
#
# Deliberately NOT proxied (same reason as caddy.nix): sonarr, radarr, bazarr, prowlarr,
# qbittorrent trust requests from localhost, which Caddy would make look local.
_: {
  flake.nixosModules.server-caddy-lan =
    { config, lib, ... }:
    let
      cfg = config.modules.services.caddy;
      domain = "home.arpa";

      apps = {
        jellyfin = 8096;
        seerr = 5055;
        kavita = 5000;
        uptime = 3001;
        navidrome = 4533;
        dash = 8080; # whatever caddy.nix serves on the bare tailnet host (Homepage)
        todo = 3456; # Vikunja
        ntfy = 2586;
      };
    in
    {
      config = lib.mkIf cfg.enable {
        services.caddy.virtualHosts = lib.mapAttrs' (
          name: port:
          lib.nameValuePair "http://${name}.${domain}" {
            extraConfig = "reverse_proxy 127.0.0.1:${toString port}";
          }
        ) apps;

        # LAN access (caddy.nix only opens 80/443 on tailscale0).
        networking.firewall.allowedTCPPorts = [ 80 ];
      };
    };
}

```

## parts/server/server.nix
```nix
# modules.server.enable turns on every home-server service. Tailscale is NOT
# included (laptop uses it too): enable modules.services.tailscale on the host.
_: {
  flake.nixosModules.server =
    { config, lib, ... }:

    {
      options.modules.server.enable = lib.mkEnableOption "all home-server services (media, apps, proxy, monitoring)";

      config = lib.mkIf config.modules.server.enable {
        assertions = [
          {
            assertion = config.modules.services.tailscale.enable;
            message = "modules.server.enable needs modules.services.tailscale.enable (Caddy certificates and firewall use it).";
          }
        ];

        modules.services = {
          jellyfin.enable = lib.mkDefault true;
          mediaStack.enable = lib.mkDefault true;
          mediaTracker.enable = lib.mkDefault true;
          kavita.enable = lib.mkDefault true;
          homepage.enable = lib.mkDefault true;
          uptimeKuma.enable = lib.mkDefault true;
          caddy.enable = lib.mkDefault true;
          openwa.enable = lib.mkDefault true;
          freshrss.enable = lib.mkDefault true;
          itTools.enable = lib.mkDefault true;
          stirlingPdf.enable = lib.mkDefault true;
          books.enable = lib.mkDefault true;
        };
      };
    };
}

```

## parts/server/stirling-pdf.nix
```nix
# Stirling PDF on localhost:8085 (8080 is Homepage), HTTPS via Caddy at :18085 (tailnet only).
_: {
  flake.nixosModules.server-stirling-pdf =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.stirlingPdf;
      host = "desktop.tailc8366c.ts.net";
      backend = 8085;
      port = 18085;
      # The nixpkgs service Python lacks pdf2image (png_to_webp.py needs it).
      # Same modules as its env plus pdf2image, first on the service PATH.
      python = pkgs.python3.withPackages (
        ps: with ps; [
          pdf2image
          pillow
          numpy
          opencv4
          weasyprint
          fonttools
        ]
      );
    in
    {
      options.modules.services.stirlingPdf.enable = lib.mkEnableOption "Stirling PDF";

      config = lib.mkIf cfg.enable {
        services.stirling-pdf = {
          enable = true;
          environment.SERVER_PORT = backend;
        };
        systemd.services.stirling-pdf.path = lib.mkBefore [ python ];
        services.caddy.enable = true;
        services.caddy.virtualHosts."${host}:${toString port}".extraConfig =
          "reverse_proxy 127.0.0.1:${toString backend}";
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ port ];
      };
    };
}

```

## parts/server/books.nix
```nix
# Kapowarr (comics) + Shelfmark (books), Docker, localhost only; HTTPS via Caddy (tailnet only).
#   Kapowarr  https://\<host\>:15656 -> <mediaDir>/Comics
#   Shelfmark https://\<host\>:18084 -> <mediaDir>/Books
_: {
  flake.nixosModules.server-books =
    { config, lib, ... }:

    let
      cfg = config.modules.services.books;
      host = "desktop.tailc8366c.ts.net";
      media = config.modules.services.jellyfin.mediaDir;
    in
    {
      options.modules.services.books.enable = lib.mkEnableOption "Kapowarr and Shelfmark";

      config = lib.mkIf cfg.enable {
        virtualisation.docker.enable = true;
        virtualisation.oci-containers.backend = "docker";

        virtualisation.oci-containers.containers = {
          kapowarr = {
            image = "mrcas/kapowarr:latest";
            ports = [ "127.0.0.1:5656:5656" ];
            volumes = [
              "/var/lib/kapowarr:/app/db"
              "/mnt/storage/downloads/kapowarr:/app/temp_downloads"
              "${media}/Comics:/comics-1"
              "${media}/Manga:/manga-1"
            ];
          };
          warp = {
            image = "caomingjun/warp:latest";
            ports = [ "172.17.0.1:1080:1080" ];
            extraOptions = [
              "--cap-add=NET_ADMIN"
              "--device=/dev/net/tun"
              "--sysctl=net.ipv4.conf.all.src_valid_mark=1"
            ];
            volumes = [ "/var/lib/warp:/var/lib/cloudflare-warp" ];
          };
          shelfmark = {
            image = "ghcr.io/calibrain/shelfmark:latest";
            ports = [ "127.0.0.1:8084:8084" ];
            environment = {
              PUID = "1000"; # jano
              PGID = "100"; # users
            };
            volumes = [
              "/var/lib/shelfmark:/config"
              "${media}/Books:/books"
            ];
          };
        };

        systemd.tmpfiles.rules = [
          "d /var/lib/kapowarr 0755 root root -"
          "d /var/lib/shelfmark 0755 jano users -"
          "d /mnt/storage/downloads/kapowarr 0775 root users -"
          ''d "${media}/Comics" 0775 jano users -''
          ''d "${media}/Manga" 0775 jano users -''
        ];

        services.caddy.enable = true;
        services.caddy.virtualHosts."${host}:15656".extraConfig = "reverse_proxy 127.0.0.1:5656";
        services.caddy.virtualHosts."${host}:18084".extraConfig = "reverse_proxy 127.0.0.1:8084";
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [
          15656
          18084
        ];
        networking.firewall.interfaces."docker0".allowedTCPPorts = [
          8989
          7878
          9696
          8686
          6767
          5055
          8112
          1080
        ];
      };
    };
}

```

## parts/server/media-tracker.nix
```nix
# Media tracker: scans /mnt/storage/media (Movies, TV Shows, Music, Books), reads file
# metadata (ffprobe, EPUB/PDF/ComicInfo) and registers new content in an .xlsx tracker
# as OnServer. Triggered by path watchers on the library folders + a periodic timer.
_: {
  flake.nixosModules.server-media-tracker =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.mediaTracker;

      py = pkgs.python3.withPackages (ps: [ ps.openpyxl ]);

      script = pkgs.writeShellScript "media-tracker" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.ffmpeg-headless
            pkgs.poppler-utils
          ]
        }:$PATH
        export MEDIA_DIR=${lib.escapeShellArg cfg.mediaDir}
        export TRACKER_FILE=${lib.escapeShellArg cfg.trackerFile}
        export STATE_FILE=/var/lib/media-tracker/state.json
        export SETTLE_SECONDS=${toString cfg.settleSeconds}
        export DIR_MOVIES=${lib.escapeShellArg cfg.folders.movies}
        export DIR_SHOWS=${lib.escapeShellArg cfg.folders.shows}
        export DIR_MUSIC=${lib.escapeShellArg cfg.folders.music}
        export DIR_BOOKS=${lib.escapeShellArg cfg.folders.books}
        exec ${py}/bin/python3 ${../../assets/media-tracker/tracker.py}
      '';

      # systemd path unit names can't contain spaces, so use fixed names.
      watched = {
        movies = cfg.folders.movies;
        shows = cfg.folders.shows;
        music = cfg.folders.music;
        books = cfg.folders.books;
      };
    in
    {
      options.modules.services.mediaTracker = {
        enable = lib.mkEnableOption "media tracker (registers new files from the media library in an xlsx)";

        mediaDir = lib.mkOption {
          type = lib.types.path;
          default = config.modules.services.jellyfin.mediaDir;
          description = "Root of the media library.";
        };

        trackerFile = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storage/tracker/server-tracker.xlsx";
          description = "Spreadsheet to update (created if missing). Keep it outside the media dir.";
        };

        user = lib.mkOption {
          type = lib.types.str;
          default = "jano";
          description = "User the scan runs as (owns the xlsx).";
        };

        folders = {
          movies = lib.mkOption {
            type = lib.types.str;
            default = "Movies";
          };
          shows = lib.mkOption {
            type = lib.types.str;
            default = "TV Shows";
          };
          music = lib.mkOption {
            type = lib.types.str;
            default = "Music";
          };
          books = lib.mkOption {
            type = lib.types.str;
            default = "Books";
          };
        };

        settleSeconds = lib.mkOption {
          type = lib.types.int;
          default = 120;
          description = "Ignore files modified more recently than this (unfinished downloads).";
        };

        interval = lib.mkOption {
          type = lib.types.str;
          default = "15min";
          description = "Fallback periodic scan (catches changes deeper than the watched folders).";
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.tmpfiles.rules = [
          "d ${builtins.dirOf cfg.trackerFile} 0775 ${cfg.user} users -"
        ];

        systemd.services.media-tracker = {
          description = "Register new media files in the tracker spreadsheet";
          unitConfig.StartLimitIntervalSec = 0;
          after = [ "local-fs.target" ];
          serviceConfig = {
            Type = "oneshot";
            User = cfg.user;
            ExecStart = script;
            StateDirectory = "media-tracker";
            Nice = 19;
            IOSchedulingClass = "idle";
            # Hardening: read-only media, write only the tracker dir + state.
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateTmp = true;
            NoNewPrivileges = true;
            ReadOnlyPaths = [ cfg.mediaDir ];
            ReadWritePaths = [ (builtins.dirOf cfg.trackerFile) ];
          };
        };

        # Fires when something is added/removed directly inside a library folder.
        systemd.paths = lib.mapAttrs' (
          name: folder:
          lib.nameValuePair "media-tracker-${name}" {
            wantedBy = [ "multi-user.target" ];
            pathConfig = {
              PathChanged = "${cfg.mediaDir}/${folder}";
              Unit = "media-tracker.service";
              TriggerLimitIntervalSec = "60s";
              TriggerLimitBurst = 1000;
            };
          }
        ) watched;

        systemd.timers.media-tracker = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnBootSec = "2min";
            OnUnitActiveSec = cfg.interval;
            Persistent = true;
          };
        };
      };
    };
}

```

## parts/server/media-stack.nix
```nix
# Media automation: Prowlarr (indexers) -> Sonarr/Radarr/Lidarr (library) -> qBittorrent (downloads)
# -> /mnt/storage/media (Jellyfin), plus Jellyseerr (request page) and Bazarr (subtitles).
# Web UIs are only opened on the tailscale0 interface.
_: {
  flake.nixosModules.server-media-stack =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.mediaStack;
      ports = {
        sonarr = 8989;
        radarr = 7878;
        prowlarr = 9696;
        lidarr = 8686;
        bazarr = 6767;
        jellyseerr = 5055;
        qbittorrent = 8112; # not 8080: Homepage uses it
      };
    in
    {
      options.modules.services.mediaStack = {
        enable = lib.mkEnableOption "Sonarr, Radarr, Lidarr, Bazarr, Prowlarr, qBittorrent and Jellyseerr";

        mediaDir = lib.mkOption {
          type = lib.types.path;
          default = config.modules.services.jellyfin.mediaDir;
          description = "Media library root (Jellyfin reads it, Sonarr/Radarr write it).";
        };

        downloadDir = lib.mkOption {
          type = lib.types.path;
          default = "/mnt/storage/downloads";
          description = "Where qBittorrent downloads (same disk as mediaDir so imports are instant hardlinks/moves).";
        };

        qbittorrent.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Run qBittorrent as the download client (turn off if you bring your own).";
        };
      };

      config = lib.mkIf cfg.enable {
        # Shared "users" group so jano, Jellyfin and the *arr apps can all read/write the library.
        services.sonarr = {
          enable = true;
          group = "users";
        };
        services.radarr = {
          enable = true;
          group = "users";
        };
        services.prowlarr.enable = true;
        services.lidarr = {
          enable = true;
          group = "users";
        };
        # Bazarr writes .srt files next to the media, so it needs the shared group too.
        services.bazarr = {
          enable = true;
          group = "users";
          listenPort = ports.bazarr;
        };
        services.seerr.enable = true; # renamed from services.jellyseerr

        services.qbittorrent = lib.mkIf cfg.qbittorrent.enable {
          enable = true;
          group = "users";
          webuiPort = ports.qbittorrent;
          serverConfig.Preferences.WebUI = {
            LocalHostAuth = false;
            AuthSubnetWhitelistEnabled = true;
            AuthSubnetWhitelist = "172.16.0.0/12";
            HostHeaderValidation = false;
            CSRFProtection = false;
          };
          serverConfig.BitTorrent."Session\\GlobalMaxRatio" = "0.01";
        };

        environment.systemPackages = [
          (pkgs.writeShellScriptBin "magnet-add" ''
            ${pkgs.curl}/bin/curl -s -F "urls=$1" \
              http://127.0.0.1:${toString ports.qbittorrent}/api/v2/torrents/add
          '')
          (pkgs.makeDesktopItem {
            name = "magnet-add";
            desktopName = "Add magnet to qBittorrent";
            exec = "magnet-add %u";
            mimeTypes = [ "x-scheme-handler/magnet" ];
            noDisplay = true;
          })
        ];

        xdg.mime.defaultApplications."x-scheme-handler/magnet" = "magnet-add.desktop";

        # Group-writable files so jano can still manage what the apps create.
        systemd.services.sonarr.serviceConfig.UMask = lib.mkForce "0002";
        systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
        systemd.services.lidarr.serviceConfig.UMask = lib.mkForce "0002";
        systemd.services.bazarr.serviceConfig.UMask = lib.mkForce "0002";
        systemd.services.qbittorrent.serviceConfig.UMask = lib.mkIf cfg.qbittorrent.enable (
          lib.mkForce "0002"
        );

        systemd.tmpfiles.rules = [
          ''d "${cfg.mediaDir}/Movies" 0775 jano users -''
          ''d "${cfg.mediaDir}/TV Shows" 0775 jano users -''
          ''d "${cfg.mediaDir}/Music" 0775 jano users -''
          ''d "${cfg.mediaDir}/Books" 0775 jano users -''
          ''d "${cfg.downloadDir}" 0775 jano users -''
        ];

        # Reachable over Tailscale only.
        networking.firewall.interfaces."tailscale0".allowedTCPPorts = lib.attrValues ports;
      };
    };
}

```

## parts/lib.nix
```nix
# Shared helpers.
#   flake.lib.commonModules  every feature module that is switched by an option (or is plain
#                            config every host wants). A host gets all of them and turns the
#                            ones it needs on with modules.*; the order is the old loader's.
#   flake.lib.mkHost         the one place that builds a nixosSystem. Strings in `modules` are
#                            names under flake.nixosModules, anything else is passed through.
# Host-only modules (no enable switch, e.g. server-vikunja) are listed by the host itself.
{
  inputs,
  self,
  lib,
  ...
}:
let
  system = "x86_64-linux";
  theme = import ./theme/_palette.nix;

  commonModules = [
    # core
    "core-boot"
    "core-nix"
    "core-users"
    "core-locale"
    "core-fonts"
    "core-shell"
    "core-home-manager"
    # desktop
    "desktop-compositor"
    "desktop-dotfiles"
    "desktop-session"
    "desktop-shell"
    # dev
    "dev-fullstack"
    "dev-java"
    # hardware
    "hardware"
    "hardware-bluetooth"
    "hardware-firmware"
    "hardware-drives"
    "hardware-nvidia"
    "hardware-cachyos"
    "hardware-openrgb"
    # programs
    "programs"
    "programs-lean"
    "programs-full"
    "programs-apps"
    "programs-files"
    "programs-spotify"
    "programs-deskflow"
    "nyaa-si"
    "programs-ytm-player"
    "programs-ytui"
    # server
    "server-books"
    "server-caddy-lan"
    "server-caddy"
    "server-freshrss"
    "server-homepage"
    "server-it-tools"
    "server-jellyfin"
    "server-kavita"
    "server-media-stack"
    "server-media-tracker"
    "server-openwa"
    "server"
    "server-stirling-pdf"
    "server-uptime-kuma"
    # services
    "services"
    "services-networking"
    "services-audio"
    "services-printing"
    "services-ssh"
    "services-flatpak"
    "services-waydroid"
    "services-powertop"
    "services-smartd"
    "services-artcraft"
    "services-virtualbox"
    "services-qmk"
    "services-tailscale"
    # theme
    "theme"
    # gaming
    "gaming"
  ];

  resolve = m: if builtins.isString m then self.nixosModules.${m} else m;
in
{
  flake.lib = {
    inherit commonModules;

    mkHost =
      { modules }:
      inputs.nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs theme; };
        modules = [
          inputs.home-manager.nixosModules.home-manager
          inputs.niri-flake.nixosModules.niri
          inputs.noctalia.nixosModules.default
          inputs.stylix.nixosModules.stylix
          inputs.nix-gaming.nixosModules.platformOptimizations
          inputs.jovian.nixosModules.default
        ]
        ++ map resolve (lib.unique modules)
        ++ [
          {
            nixpkgs.overlays = [ self.overlays.default ];
          }
        ];
      };
  };
}

```

## parts/desktop/compositor.nix
```nix
# Compositor switch: modules.desktop.compositor = "niri" | "none".
# The shell (bar, panels, notifications) is chosen separately in shell.nix.
# niri.service pulls in graphical-session.target, so the shell's user unit starts with it.
# kitty (terminal) is installed with the compositor.
_: {
  flake.nixosModules.desktop-compositor =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.modules.desktop;
      sys = pkgs.stdenv.hostPlatform.system;
    in
    {
      options.modules.desktop.compositor = lib.mkOption {
        type = lib.types.enum [
          "niri"
          "none"
        ];
        default = "none";
        description = "Compositor installed and offered at the login screen. The shell is modules.desktop.shell.";
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          (lib.mkIf (cfg.compositor != "none") {
            environment.systemPackages = [
              pkgs.kitty
            ];
          })
          (lib.mkIf (cfg.compositor == "niri") {
            programs.niri.enable = true;
            programs.niri.package = inputs.niri-flake.packages.${sys}.niri-unstable;
            services.displayManager.defaultSession = "niri";
          })
        ]
      );
    };
}

```

## parts/desktop/shell.nix
```nix
# Shell switch: modules.desktop.shell = "noctalia" | "none".
# The shell is the bar, panels, notifications and wallpaper layer (Noctalia v5, C++). It runs as
# a systemd user unit that niri.service pulls in through graphical-session.target.
_: {
  flake.nixosModules.desktop-shell =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.modules.desktop;
      noctalia = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
    in
    {
      options.modules.desktop.shell = lib.mkOption {
        type = lib.types.enum [
          "noctalia"
          "none"
        ];
        default = "noctalia";
        description = "Shell started in the session. Needs a compositor; \"none\" starts no shell.";
      };

      config = lib.mkIf (cfg.enable && cfg.compositor != "none" && cfg.shell == "noctalia") {
        programs.noctalia = {
          enable = true;
          package = noctalia;
          systemd.enable = true;
        };

        # Video wallpaper plugin (noctalia/mpvpaper) shells out to this.
        environment.systemPackages = [
          pkgs.mpvpaper
          pkgs.nix-search-tv
        ];
      };
    };
}

```

## parts/desktop/dotfiles.nix
```nix
# Keep app-written configs inside the flake repo instead of loose files in ~/.config.
#
# ~/.config/<name> becomes a symlink to <repoPath>/hosts/<host>/dotfiles/<name> for every
# name in `names`. One folder per host, because some files are machine-specific.
# The links point at the live checkout (not the Nix store), so edits apply without a rebuild.
# `names` lists the app configs linked from the repo; add niri here once its config is tracked.
_: {
  flake.nixosModules.desktop-dotfiles =
    {
      config,
      lib,
      inputs,
      ...
    }:

    let
      cfg = config.modules.desktop.dotfiles;
      hmDag = inputs.home-manager.lib.hm.dag;
      names = [
        "kitty"
        "niri"
      ];
    in
    {
      options.modules.desktop.dotfiles = {
        enable = lib.mkEnableOption "app configs stored in the flake repo via symlinks";
        repoPath = lib.mkOption {
          type = lib.types.str;
          default = "/home/jano/Proyectos/MyNixOS";
          description = "Absolute path of this repo's checkout on the machine (the links point here).";
        };
        host = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          defaultText = lib.literalExpression "config.networking.hostName";
          description = "Folder name under dotfiles/ used by this machine.";
        };
        dir = lib.mkOption {
          type = lib.types.str;
          default = "${cfg.repoPath}/hosts/${cfg.host}/dotfiles";
          description = "Directory the configs live in.";
        };
      };

      config = lib.mkIf cfg.enable {
        home-manager.users.jano =
          { config, ... }:
          {
            home.activation.dotfilesDirs = lib.mkIf (names != [ ]) (
              hmDag.entryBefore [ "linkGeneration" ] ''
                run mkdir -p ${lib.concatMapStringsSep " " (n: "\"${cfg.dir}/${n}\"") names}
              ''
            );
            xdg.configFile = lib.genAttrs names (n: {
              source = config.lib.file.mkOutOfStoreSymlink "${cfg.dir}/${n}";
            });
          };
      };
    };
}

```

## parts/desktop/session.nix
```nix
# Desktop session: the SDDM login screen and the Wayland session basics every host shares.
# Compositor and shell come with the compositor module.
_: {
  flake.nixosModules.desktop-session =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.desktop;

      # Greeter theme for hosts without the on-screen keyboard (desktop, laptop).
      # Change embeddedTheme (astronaut, black_hole, cyberpunk, hyprland_kath,
      # japanese_aesthetic, pixel_sakura, purple_leaves...) or add themeConfig keys.
      astronaut = pkgs.sddm-astronaut.override {
        embeddedTheme = "jake_the_dog";
        themeConfig.HeaderText = "Welcome";
      };
    in
    {
      options.modules.desktop = {
        enable = lib.mkEnableOption "the desktop session (login screen, Wayland session basics)";
      };

      config = lib.mkMerge [
        (lib.mkIf cfg.enable {
          # ---- login screen ------------------------------------------------------
          # X11 greeter on every host: the reliable path with NVIDIA on desktop/laptop.
          # The session itself is Wayland.
          services.xserver.enable = true;
          services.displayManager.sddm = {
            enable = true;
            wayland.enable = false;
            extraPackages = with pkgs.kdePackages; [
              qtmultimedia
              qtsvg
              qtvirtualkeyboard
            ];
            theme = "sddm-astronaut-theme";
          };
          # SDDM prefers the last-used session over defaultSession; forget it every
          # boot so a stale choice (e.g. an old Plasma entry) can never win.
          systemd.tmpfiles.rules = lib.optional config.services.displayManager.sddm.enable "r /var/lib/sddm/state.conf";

          # ---- session basics ----------------------------------------------------
          # Electron apps (vscodium, vesktop, claude-desktop...) run natively on Wayland
          environment.sessionVariables.NIXOS_OZONE_WL = "1";
          security.polkit.enable = true;
          xdg.portal.enable = lib.mkDefault true;
          xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ]; # file picker

          programs.kdeconnect.enable = true;
          services.tumbler.enable = true;
          # Secret Service for Noctalia (Google Calendar tokens): GNOME Keyring, unlocked by the SDDM login.
          services.gnome.gnome-keyring.enable = true;
          security.pam.services.sddm.enableGnomeKeyring = true;
          hardware.bluetooth.enable = true;
          services.blueman.enable = true;
          programs.dconf.enable = true;
          programs.dconf.profiles.user.databases = [
            { settings."org/gnome/desktop/interface".icon-theme = "WhiteSur-dark"; }
            { settings."org/gnome/desktop/a11y/applications".screen-keyboard-enabled = true; }
          ];
          environment.sessionVariables.QML2_IMPORT_PATH = lib.makeSearchPath "lib/qt-6/qml" [
            pkgs.qt6.qt5compat
            pkgs.qt6.qtmultimedia
            pkgs.qt6.qtpositioning
            pkgs.qt6.qtsvg
            pkgs.kdePackages.kirigami.unwrapped
            pkgs.kdePackages.syntax-highlighting
          ];
          environment.sessionVariables.XDG_DATA_DIRS = [
            "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}"
            "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}"
          ];

          # Tools the shell and the keybinds call at runtime
          environment.systemPackages =
            with pkgs;
            [
              wl-clipboard
              cliphist
              libnotify
              grim
              slurp
              wf-recorder
              brightnessctl
              playerctl
              xdg-utils
              adwaita-icon-theme # cursor theme
              pavucontrol
              localsend-cli
              gdk-pixbuf
              librsvg
              bc
              glib
              imagemagick
            ]
            ++ lib.optional config.services.displayManager.sddm.enable astronaut;
        })

      ];
    };
}

```

## parts/services/artcraft.nix
```nix
# ArtCraft launcher (Flatpak bundle shipped in this repo). Enable with modules.artcraft.enable = true.
# Installs the bundle system-wide at boot; its runtime (org.freedesktop.Platform 26.08) comes from Flathub.
# To update: replace the .flatpak file, change `bundle` below, git add, rebuild.
_: {
  flake.nixosModules.services-artcraft =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.artcraft;
      bundle = ../../assets/artcraft/artcraft-launcher-0.13.0-linux-x86_64.flatpak;
    in
    {
      options.modules.artcraft.enable = lib.mkEnableOption "ArtCraft launcher (Flatpak bundle)";

      config = lib.mkIf cfg.enable {
        services.flatpak.enable = true;

        systemd.services.artcraft-flatpak = {
          description = "Install ArtCraft launcher Flatpak bundle";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          path = [ pkgs.flatpak ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            StateDirectory = "artcraft-flatpak";
          };
          script = ''
            stamp=/var/lib/artcraft-flatpak/installed
            if [ "$(cat "$stamp" 2>/dev/null)" = "${bundle}" ]; then exit 0; fi
            flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
            flatpak install --system -y --noninteractive --or-update --bundle ${bundle}
            echo "${bundle}" > "$stamp"
          '';
        };
      };
    };
}

```

## parts/services/powertop.nix
```nix
# powertop: automatic power tuning once per boot.
_: {
  flake.nixosModules.services-powertop =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.powertop;
    in
    {
      options.modules.services.powertop.enable = lib.mkEnableOption "powertop --auto-tune once per boot";

      config = lib.mkIf cfg.enable {
        systemd.services.powertop-auto-tune = {
          description = "Apply powertop's automatic power tuning";
          wantedBy = [ "multi-user.target" ];
          after = [ "systemd-power-save.service" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${lib.getExe pkgs.powertop} --auto-tune";
          };
        };
      };
    };
}

```

## parts/services/waydroid.nix
```nix
# Waydroid: Android in a container on top of the Wayland session.
_: {
  flake.nixosModules.services-waydroid =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.waydroid;
    in
    {
      options.modules.services.waydroid.enable =
        lib.mkEnableOption "Waydroid, Android in a container on top of the Wayland session";

      config = lib.mkIf cfg.enable {
        virtualisation.waydroid.enable = true;
        virtualisation.waydroid.package = pkgs.waydroid-nftables;
      };
    };
}

```

## parts/services/scrub.nix
```nix
# Monthly btrfs scrub of the storage pool.
# Data is "single": scrub detects bad data files but cannot repair them.
_: {
  flake.nixosModules.services-scrub = _: {
    services.btrfs.autoScrub = {
      enable = true;
      interval = "monthly";
      fileSystems = [ "/mnt/storage" ];
    };
  };
}

```

## parts/services/networking.nix
```nix
# Networking: NetworkManager, firewall, reverse-path.
# Nothing is opened on every interface any more: services open their own ports on
# tailscale0 only (see media-stack.nix, homepage.nix, caddy.nix). Jellyfin still
# opens its own.
_: {
  flake.nixosModules.services-networking =
    { config, lib, ... }:

    {
      config = lib.mkIf config.modules.services.enable {
        networking.networkmanager.enable = true;
        networking.firewall = {
          enable = true;
          # "loose" is what Tailscale needs; `false` switched reverse-path filtering off entirely.
          checkReversePath = "loose";
        };
      };
    };
}

```

## parts/services/smartd.nix
```nix
# smartd: background SMART polling.
_: {
  flake.nixosModules.services-smartd =
    { config, lib, ... }:

    let
      cfg = config.modules.services.smartd;
    in
    {
      options.modules.services.smartd.enable =
        lib.mkEnableOption "smartd, background SMART polling with journal and desktop notifications";

      config = lib.mkIf cfg.enable {
        services.smartd = {
          enable = true;
          autodetect = true;
          notifications.systembus-notify.enable = true;
        };
      };
    };
}

```

## parts/services/ssh.nix
```nix
# SSH server.
_: {
  flake.nixosModules.services-ssh =
    { config, lib, ... }:

    {
      config = lib.mkIf config.modules.services.enable {
        services.openssh.enable = true;
      };
    };
}

```

## parts/services/printing.nix
```nix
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

```

## parts/services/flatpak.nix
```nix
# Flatpak, with Flathub registered at activation.
_: {
  flake.nixosModules.services-flatpak =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    {
      config = lib.mkIf config.modules.services.enable {
        services.flatpak.enable = true;
        system.activationScripts.flathub-remote = lib.stringAfter [ "users" ] ''
          ${pkgs.flatpak}/bin/flatpak remote-add --if-not-exists --system flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
        '';
      };
    };
}

```

## parts/services/backup.nix
```nix
# Daily restic backup of service databases/configs (NOT the media itself).
# Repository lives on /mnt/ssd, a different disk than the btrfs pool.
_: {
  flake.nixosModules.services-backup = _: {
    services.restic.backups.server = {
      initialize = true;
      repository = "/mnt/ssd/restic";
      passwordFile = "/root/restic-password";
      paths = [
        "/mnt/storage/jellyfin"
        "/mnt/storage/tracker"
        "/var/lib/navidrome"
        "/var/lib/vikunja"
      ];
      exclude = [ "/mnt/storage/jellyfin/cache" ];
      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
      };
      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 4"
        "--keep-monthly 6"
      ];
    };
  };
}

```

## parts/services/audio.nix
```nix
# Audio: PipeWire (replacing PulseAudio).
_: {
  flake.nixosModules.services-audio =
    {
      config,
      lib,
      ...
    }:

    {
      config = lib.mkIf config.modules.services.enable {
        services.pulseaudio.enable = false;
        security.rtkit.enable = true;
        services.pipewire = {
          enable = true;
          alsa.enable = true;
          alsa.support32Bit = true;
          pulse.enable = true;
        };
      };
    };
}

```

## parts/services/qmk.nix
```nix
# QMK/Keychron keyboards (Via/Vial/Launcher access without root).
_: {
  flake.nixosModules.services-qmk =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.services.qmk;
    in
    {
      options.modules.services.qmk.enable =
        lib.mkEnableOption "QMK/Keychron keyboard access (Via/Vial/Launcher without root)";

      config = lib.mkIf cfg.enable {
        hardware.keyboard.qmk = {
          enable = true;
          keychronSupport = true;
        };
        services.udev.packages = [ pkgs.qmk-udev-rules ];
        services.udev.extraRules = ''
          KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", TAG+="uaccess"
        '';
      };
    };
}

```

## parts/services/virtualbox.nix
```nix
# VirtualBox: host kernel modules and the user group needed to run VMs.
_: {
  flake.nixosModules.services-virtualbox =
    {
      config,
      lib,
      ...
    }:

    let
      cfg = config.modules.services.virtualbox;
    in
    {
      options.modules.services.virtualbox.enable =
        lib.mkEnableOption "VirtualBox host support (kernel modules + vboxusers group)";

      config = lib.mkIf cfg.enable {
        virtualisation.virtualbox.host.enable = true;
        users.users.jano.extraGroups = [ "vboxusers" ];
      };
    };
}

```

## parts/services/ntfy-alerts.nix
```nix
# Push a notification to ntfy when a systemd unit fails or smartd reports a disk problem.
# Attach to a unit with: unitConfig.OnFailure = "ntfy-failure@%n.service";
_: {
  flake.nixosModules.services-ntfy-alerts =
    { pkgs, ... }:
    {
      systemd.services."ntfy-failure@" = {
        description = "Notify ntfy that %i failed";
        serviceConfig.Type = "oneshot";
        scriptArgs = "%i";
        script = ''
          ${pkgs.curl}/bin/curl -s -H "Title: $1 failed" -H "Priority: high" -H "Tags: warning" \
            -d "See: journalctl -u $1" http://127.0.0.1:2586/homelab
        '';
      };

      systemd.services.restic-backups-server.unitConfig.OnFailure = "ntfy-failure@%n.service";

      # smartd disk warnings -> ntfy (replaces the default notifier on the DEVICESCAN line).
      services.smartd.defaults.autodetected =
        let
          notify = pkgs.writeShellScript "smartd-ntfy" ''
            ${pkgs.curl}/bin/curl -s -H "Title: Disk warning: $SMARTD_DEVICE" -H "Priority: urgent" -H "Tags: rotating_light" \
              -d "$SMARTD_FAILTYPE: $SMARTD_MESSAGE" http://127.0.0.1:2586/homelab
          '';
        in
        "-a -m <nomailer> -M exec ${notify}";
    };
}

```

## parts/services/default.nix
```nix
# Services switch: modules.services.enable. Off until a host sets it.
# The services (audio, networking, ssh, ...) are their own modules in this folder.
_: {
  flake.nixosModules.services =
    { lib, ... }:
    {
      options.modules.services.enable = lib.mkEnableOption "audio, networking, printing, SSH, Flatpak and Jellyfin";
    };
}

```

## parts/services/tailscale.nix
```nix
# Tailscale VPN: tailscaled as a system service.
_: {
  flake.nixosModules.services-tailscale =
    { config, lib, ... }:

    let
      cfg = config.modules.services.tailscale;
    in
    {
      options.modules.services.tailscale.enable =
        lib.mkEnableOption "Tailscale (tailscaled system service; `tailscale up` works without sudo for jano)";

      config = lib.mkIf cfg.enable {
        services.tailscale = {
          enable = true;
          openFirewall = true; # UDP 41641: direct connections (relays work without it)
          extraSetFlags = [ "--operator=jano" ];
        };
      };
    };
}

```

## parts/packages.nix
```nix
# Packages, apps and the overlay. The package definitions are plain callPackage files in ../pkgs.
# One nixpkgs instance (with our overlay) is shared by every perSystem part (packages, dev shell,
# formatter): each extra `import nixpkgs` is more evaluation time on every command.
{ inputs, self, ... }:
{
  flake.overlays.default = import ../pkgs/overlay.nix inputs;

  perSystem =
    { system, pkgs, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
        config.allowUnfree = true;
      };

      packages = {
        inherit (pkgs)
          nyaa-si
          localsend-cli
          matugen
          ;
      };

      apps = {
        nyaa-si = {
          type = "app";
          program = "${pkgs.nyaa-si}/bin/nyaa-si";
          meta.description = "nyaa.si TUI explorer and BitTorrent client";
        };
      };
    };
}

```

## parts/theme/_palette.nix
```nix
# Central theme definition for the whole system.
# A single source of truth — every module reads its colors/fonts from here,
# so changing `current` restyles the shells, terminals, GTK, Qt, SDDM...
let
  # Available schemes
  schemes = {
    catppuccin-mocha = {
      name = "catppuccin-mocha";

      # Catppuccin mocha palette (as used by the system24 Discord theme)
      palette = {
        base = "#1e1e2e"; # main background
        mantle = "#181825"; # secondary background
        crust = "#11111b"; # deepest background

        surface0 = "#313244"; # cards, hover, buttons
        surface1 = "#45475a"; # borders, clicked
        surface2 = "#585b70"; # muted elements

        overlay0 = "#6c7086";
        overlay1 = "#7f849c";
        overlay2 = "#9399b2";

        subtext0 = "#a6adc8";
        subtext1 = "#bac2de";
        text = "#cdd6f4"; # main foreground

        lavender = "#b4befe";
        blue = "#89b4fa";
        sapphire = "#74c7ec";
        sky = "#89dceb";
        teal = "#94e2d5";
        green = "#a6e3a1";
        yellow = "#f9e2af";
        peach = "#fab387";
        maroon = "#eba0ac";
        red = "#f38ba8";
        mauve = "#cba6f7"; # accent (system24 purple)
        pink = "#f5c2e7";
        flamingo = "#f2cdcd";
        rosewater = "#f5e0dc";
      };

      # Semantic aliases used by individual apps
      ui = {
        bg = "base";
        bgAlt = "mantle";
        bgDeep = "crust";
        surface = "surface0";
        surfaceAlt = "surface1";
        text = "text";
        textMuted = "subtext1";
        textSubtle = "overlay1";
        accent = "mauve";
        accentAlt = "lavender";
        error = "red";
        ok = "green";
        warn = "yellow";
        border = "surface1";
      };

      fonts = {
        sans = "Inter";
        serif = "Lora";
        mono = "DM Mono";
        terminal = "JetBrainsMono Nerd Font"; # nerd glyphs needed by starship
      };
    };
  };

  # Theme currently in use. Swap this name to restyle the whole system.
  current = "catppuccin-mocha";
  scheme = schemes.${current};
in
scheme
// {
  inherit schemes current;

  # Resolve a ui alias (or raw palette key) to its hex color.
  # e.g. theme.color "bg" -> "#1e1e2e"
  color = key: scheme.palette.${scheme.ui.${key} or key};
}

```

## parts/theme/stylix.nix
```nix
# Stylix: system-wide theme from one base16 scheme (Gruvbox dark). Independent of the shell.
_: {
  flake.nixosModules.theme-stylix =
    { pkgs, theme, ... }:
    {
      stylix = {
        enable = true;
        polarity = "dark";
        cursor = {
          package = pkgs.callPackage ../../pkgs/n-cursor.nix { };
          name = "N-Murder-Drones";
          size = 24;
        };
        base16Scheme = "${pkgs.base16-schemes}/share/themes/gruvbox-dark-hard.yaml";
        fonts = {
          sansSerif = {
            package = pkgs.inter;
            name = theme.fonts.sans;
          };
          monospace = {
            package = pkgs.nerd-fonts.jetbrains-mono;
            name = theme.fonts.terminal;
          };
        };
      };

      # niri-flake would generate its own config.kdl; yours is managed from dotfiles.
      home-manager.sharedModules = [ { stylix.targets.niri.enable = false; } ];
    };
}

```

## parts/theme/default.nix
```nix
# Theme: Home Manager config for user jano (GTK, Qt), switched by modules.theme.enable.
# palette (plain data) is parts/theme/_palette.nix: lib.nix passes it to every module as `theme`.
# GTK/Qt colours, fonts and cursor come from Stylix (theme-stylix); the Home Manager part below
# only keeps the account basics and the icon theme.
_: {
  flake.nixosModules.theme =
    { config, lib, ... }:
    {
      options.modules.theme.enable = lib.mkEnableOption "Home Manager theming (GTK, Qt)";

      config = lib.mkIf config.modules.theme.enable {
        home-manager.users.jano =
          { pkgs, ... }:
          {
            home.username = "jano";
            home.homeDirectory = "/home/jano";
            home.stateVersion = "26.05";

            home.packages = [ pkgs.jq ];

            gtk = {
              enable = true;
              iconTheme = {
                name = "MacTahoe-dark";
                package = pkgs.callPackage ../../pkgs/mactahoe-icons.nix { };
              };
            };

            xdg.configFile."gtk-3.0/settings.ini".force = true;
            xdg.configFile."gtk-4.0/settings.ini".force = true;
          };
      };
    };
}

```

## parts/gaming.nix
```nix
# Gaming: steam + gamescope, gamemode, and the `all` bundle.
{ inputs, ... }: {
  flake.nixosModules.gaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.gaming;
    in
    {
      options.modules.gaming = {
        all = lib.mkEnableOption "every gaming module (steam, gamemode)";
        steam = lib.mkEnableOption "Steam";
        gamemode = lib.mkEnableOption "GameMode";
        decky = lib.mkEnableOption "Decky Loader (Steam plugin loader, for CSS Loader themes)";
      };

      config = lib.mkMerge [
        # Bundle: members use mkDefault, so a host can still turn one off.
        (lib.mkIf cfg.all {
          modules.gaming.steam = lib.mkDefault true;
          modules.gaming.gamemode = lib.mkDefault true;
        })

        (lib.mkIf cfg.gamemode {
          programs.gamemode.enable = true;
          users.users.jano.extraGroups = [ "gamemode" ];
        })

        (lib.mkIf cfg.decky {
          nixpkgs.config.permittedInsecurePackages = [ "pnpm-9.15.9" ];
          jovian.decky-loader = {
            enable = true;
            user = "jano";
            package =
              (import inputs.jovian-decky.inputs.nixpkgs {
                inherit (pkgs.stdenv.hostPlatform) system;
                overlays = [ inputs.jovian-decky.overlays.default ];
              }).jovianPackages.decky-loader;
            extraPackages = [ pkgs.python3 ];
          };
        })

        (lib.mkIf cfg.steam {
          programs.steam = {
            enable = true;
            remotePlay.openFirewall = true;
            localNetworkGameTransfers.openFirewall = true;
            gamescopeSession.enable = true;
            platformOptimizations.enable = true;
          };
          programs.gamescope = {
            enable = true;
            capSysNice = false;
          };
          hardware.graphics.enable32Bit = true;
          nix.settings = {
            substituters = [ "https://nix-gaming.cachix.org" ];
            trusted-public-keys = [ "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4=" ];
          };
          environment.systemPackages = [
            pkgs.xwayland-satellite
            pkgs.vulkan-tools
            (lib.hiPrio (pkgs.makeDesktopItem {
              name = "steam";
              desktopName = "Steam";
              comment = "Application for managing and playing games on Steam";
              exec = "steam -gamepadui %U";
              icon = "steam";
              categories = [ "Network" "FileTransfer" "Game" ];
              mimeTypes = [ "x-scheme-handler/steam" "x-scheme-handler/steamlink" ];
            }))
          ];
        })
      ];
    };
}

```

## parts/programs/files.nix
```nix
# File management: Nautilus (default for folders), Yazi and its previewers, archive tools, gvfs.
_: {
  flake.nixosModules.programs-files =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.programs.files;
    in
    {
      options.modules.programs.files.enable = lib.mkEnableOption "file managers and archive tools";

      config = lib.mkIf cfg.enable {
        environment.systemPackages = with pkgs; [
          nautilus
          yazi
          ffmpegthumbnailer
          poppler-utils
          p7zip
          unzip
          zip
        ];

        services.gvfs.enable = true;

        xdg.mime.defaultApplications = {
          "inode/directory" = "org.gnome.Nautilus.desktop";
          "application/x-gnome-saved-search" = "org.gnome.Nautilus.desktop";
        };
      };
    };
}

```

## parts/programs/nyaa-si.nix
```nix
# nyaa-si program module (programs.nyaa-si.enable): nyaa.si TUI explorer + BitTorrent client.
_: {
  flake.nixosModules.nyaa-si =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.nyaa-si;
    in
    {
      options.programs.nyaa-si = {
        enable = lib.mkEnableOption "nyaa-si, nyaa.si TUI explorer and BitTorrent client";
        package = lib.mkPackageOption pkgs "nyaa-si" { };
      };

      config = lib.mkIf cfg.enable {
        environment.systemPackages = [ cfg.package ];
      };
    };
}

```

## parts/programs/lean.nix
```nix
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

```

## parts/programs/spotify.nix
```nix
# Spotify through Spicetify (colours from Stylix, Marketplace). The spicetify NixOS module is always
# imported (it only declares options); nothing is installed until modules.programs.spotify.enable.
_: {
  flake.nixosModules.programs-spotify =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.modules.programs.spotify;
      spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      imports = [ inputs.spicetify-nix.nixosModules.default ];

      options.modules.programs.spotify.enable = lib.mkEnableOption "Spotify with Spicetify";

      config = lib.mkIf cfg.enable {
        programs.spicetify = {
          enable = true;

          enabledCustomApps = with spicePkgs.apps; [
            marketplace
          ];
        };
      };
    };
}

```

## parts/programs/ytui.nix
```nix
# ytui (programs.ytui.enable): keyboard-driven TUI download manager for yt-dlp, from PyPI.
_: {
  flake.nixosModules.programs-ytui =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.ytui;
      ytui = pkgs.python3Packages.buildPythonApplication rec {
        pname = "ytui-media";
        version = "0.1.5";
        pyproject = true;

        src = pkgs.python3Packages.fetchPypi {
          pname = "ytui_media";
          inherit version;
          hash = "sha256-VG8oKxchu4KEld9QmK3VIn8YVutYaGRI7TxHnM+4+BI=";
        };

        build-system = [ pkgs.python3Packages.setuptools ];
        dependencies = with pkgs.python3Packages; [
          textual
          rich
          yt-dlp
          mutagen
          arabic-reshaper
          python-bidi
        ];

        pythonRelaxDeps = true; # nixpkgs 26.05 may lag the pinned minimums
        doCheck = false;
        makeWrapperArgs = [ "--prefix PATH : ${lib.makeBinPath [ pkgs.ffmpeg ]}" ];
        meta.mainProgram = "ytui";
      };
    in
    {
      options.programs.ytui = {
        enable = lib.mkEnableOption "ytui, TUI download manager for yt-dlp";
        package = lib.mkOption {
          type = lib.types.package;
          default = ytui;
          description = "The ytui package.";
        };
      };

      config = lib.mkIf cfg.enable {
        environment.systemPackages = [ cfg.package ];
      };
    };
}

```

## parts/programs/ytm-player.nix
```nix
# ytm-player (programs.ytm-player.enable): YouTube Music TUI, packaged by its upstream flake.
_: {
  flake.nixosModules.programs-ytm-player =
    {
      config,
      lib,
      inputs,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.ytm-player;
      system = pkgs.stdenv.hostPlatform.system;
    in
    {
      options.programs.ytm-player = {
        enable = lib.mkEnableOption "ytm-player, YouTube Music TUI";
        package = lib.mkOption {
          type = lib.types.package;
          default = inputs.ytm-player.packages.${system}.default;
          description = "Use ytm-player-full for Discord, Last.fm and Spotify import.";
        };
      };

      config = lib.mkIf cfg.enable {
        environment.systemPackages = [ cfg.package ];
      };
    };
}

```

## parts/programs/creamlinux.nix
```nix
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

```

## parts/programs/deskflow.nix
```nix
# Deskflow server/client services (deskflow >= 1.2x: single `deskflow-core <server|client>` binary).
# Screen layout / server address live in Deskflow's own settings (configure once in the `deskflow` GUI).
_: {
  flake.nixosModules.programs-deskflow =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.programs;
      mkService = mode: {
        description = "Deskflow keyboard/mouse ${mode}";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${pkgs.deskflow}/bin/deskflow-core ${mode}";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };
    in
    {
      systemd.user.services.deskflow-server = lib.mkIf (cfg.enable && cfg.deskflow.role == "server") (
        mkService "server"
      );
      systemd.user.services.deskflow-client = lib.mkIf (cfg.enable && cfg.deskflow.role == "client") (
        mkService "client"
      );
    };
}

```

## parts/programs/apps.nix
```nix
# Everyday apps: browser, chat, password manager, VPN.
_: {
  flake.nixosModules.programs-apps =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    let
      cfg = config.modules.programs.apps;
      system = pkgs.stdenv.hostPlatform.system;
    in
    {
      options.modules.programs.apps.enable =
        lib.mkEnableOption "everyday apps (Zen, Vesktop, Bazaar, Bitwarden, Serein, Viu)";

      config = lib.mkIf cfg.enable {
        environment.systemPackages = with pkgs; [
          moonlight-qt
          inputs.zen-browser.packages.${system}.default
          obsidian
          android-tools
          vesktop
          inputs.serein.packages.${pkgs.stdenv.hostPlatform.system}.default
          strawberry
          parabolic
          bazaar
          bitwarden-cli
          inputs.viu.packages.${system}.default
          stirling-pdf-desktop
        ];
      };
    };
}

```

## parts/programs/full.nix
```nix
# Full profile (desktop, laptop): a bundle. It switches on every program module a full machine has.
# Members use mkDefault, so a host can still turn one off.
_: {
  flake.nixosModules.programs-full =
    { config, lib, ... }:
    let
      cfg = config.modules.programs;
    in
    {
      config = lib.mkIf (cfg.enable && cfg.profile == "full") {
        modules.dev.java = lib.mkDefault true;
        modules.dev.fullstack = lib.mkDefault true;

        modules.programs.apps.enable = lib.mkDefault true;
        modules.programs.files.enable = lib.mkDefault true;
        modules.programs.spotify.enable = lib.mkDefault true;
      };
    };
}

```

## parts/programs/default.nix
```nix
# Program sets: modules.programs.enable, .profile and .deskflow.*
# Each program is its own module in this folder.
_: {
  flake.nixosModules.programs =
    {
      lib,
      ...
    }:

    {
      options.modules.programs = {
        enable = lib.mkEnableOption "the program sets (lean/full profile, deskflow)";

        profile = lib.mkOption {
          type = lib.types.enum [
            "full"
            "lean"
          ];
          default = "full";
          description = "Which program set this host gets. 'lean' is for low-RAM / small-disk machines.";
        };

        deskflow = {
          role = lib.mkOption {
            type = lib.types.enum [
              "none"
              "server"
              "client"
            ];
            default = "none";
            description = "Deskflow keyboard/mouse sharing: 'server' serves this host's input, 'client' consumes another server's, 'none' only installs the binary.";
          };
          serverAddress = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "Host (name or IP) of the deskflow server, for role = 'client'.";
          };
        };
      };
    };
}

```

## parts/programs/music-dl.nix
```nix
# music-dl: download music as real audio with tags + cover, into Artist/Album/ folders
_: {
  flake.nixosModules.programs-music-dl =
    { pkgs, ... }:
    let
      musicDir = "/mnt/storage/media/Music";
      musicDl = pkgs.writeShellApplication {
        name = "music-dl";
        runtimeInputs = [
          pkgs.yt-dlp
          pkgs.ffmpeg
        ];
        text = ''
          if [ "$#" -eq 0 ]; then
            echo "Usage: music-dl <music.youtube.com album/playlist URL> [more URLs]"
            exit 1
          fi
          yt-dlp -x --audio-format mp3 --audio-quality 0 \
            --embed-metadata --embed-thumbnail --convert-thumbnails jpg \
            -o "${musicDir}/%(album_artist,artist,uploader)s/%(album,playlist_title)s/%(title)s.%(ext)s" \
            "$@"
        '';
      };
    in
    {
      environment.systemPackages = [ musicDl ];
      environment.shellAliases.mdl = "music-dl";
    };
}

```

## parts/programs/rscord.nix
```nix
# rscord: native Discord client (own flake in ~/Proyectos/rscord).
{ inputs, ... }:
{
  flake.nixosModules.programs-rscord = {
    imports = [ inputs.rscord.nixosModules.default ];
    programs.rscord.enable = true;
  };
}

```

## parts/hardware/openrgb.nix
```nix
# OpenRGB: RGB control for RAM, motherboard headers and fans.
# Off until a host sets modules.hardware.openrgb.enable.
# Usage: rgb on [hex] | rgb off | rgb toggle
_: {
  flake.nixosModules.hardware-openrgb =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.modules.hardware.openrgb;
    in
    {
      options.modules.hardware.openrgb = {
        enable = lib.mkEnableOption "OpenRGB server and the `rgb` on/off command";

        motherboard = lib.mkOption {
          type = lib.types.enum [
            "amd"
            "intel"
          ];
          default = "amd";
          description = "Motherboard platform, used to load the right i2c driver for RAM and headers.";
        };

        defaultColor = lib.mkOption {
          type = lib.types.str;
          default = "8b5cf6";
          description = "Hex color used by `rgb on` when none is given.";
        };
      };

      config = lib.mkIf cfg.enable {
        services.hardware.openrgb = {
          enable = true;
          inherit (cfg) motherboard;
        };

        environment.systemPackages = [
          (pkgs.writeShellScriptBin "rgb" ''
            state="''${XDG_RUNTIME_DIR:-/tmp}/rgb-state"
            orgb() { ${pkgs.openrgb}/bin/openrgb --client localhost "$@"; }
            # Paint every device one color. Direct mode first (Corsair RAM has no
            # Static), then Static; devices that support neither are skipped.
            paint() {
              n=$(orgb --list-devices | ${pkgs.gnugrep}/bin/grep -c '^[0-9]*: ')
              for i in $(${pkgs.coreutils}/bin/seq 0 $((n - 1))); do
                out=$(orgb -d "$i" --mode direct --color "$1" 2>&1)
                if echo "$out" | ${pkgs.gnugrep}/bin/grep -q '^Error'; then
                  out=$(orgb -d "$i" --mode static --color "$1" 2>&1)
                  if echo "$out" | ${pkgs.gnugrep}/bin/grep -q '^Error'; then
                    echo "device $i: no direct/static mode, skipped" >&2
                  fi
                fi
              done
            }
            on()  { paint "''${1:-${cfg.defaultColor}}"; echo on > "$state"; }
            off() { paint 000000; echo off > "$state"; }
            case "''${1:-toggle}" in
              on)     on "''${2:-}" ;;
              off)    off ;;
              toggle) if [ "$(cat "$state" 2>/dev/null)" = on ]; then off; else on; fi ;;
              *)      echo "usage: rgb [on [hex]|off|toggle]"; exit 1 ;;
            esac
          '')
        ];
      };
    };
}

```

## parts/hardware/drives.nix
```nix
# External drives (switchable). Currently none configured.
_: {
  flake.nixosModules.hardware-drives =
    _:

    {
    };
}

```

## parts/hardware/nvidia.nix
```nix
# NVIDIA driver. Off until a host sets modules.hardware.nvidia.enable.
_: {
  flake.nixosModules.hardware-nvidia =
    { config, lib, ... }:

    let
      cfg = config.modules.hardware.nvidia;
    in
    {
      options.modules.hardware.nvidia.enable = lib.mkEnableOption "the NVIDIA driver";

      config = lib.mkIf cfg.enable {
        services.xserver.videoDrivers = [ "nvidia" ];
        hardware.nvidia = {
          package = lib.mkDefault config.boot.kernelPackages.nvidiaPackages.legacy_580;
          open = lib.mkDefault false;
          modesetting.enable = true;
          powerManagement.enable = true;
          nvidiaSettings = true;
        };
      };
    };
}

```

## parts/hardware/cachyos.nix
```nix
# CachyOS kernel overlay (nix-cachyos-kernel, pinned build). Off on every host today;
# a host opts in with modules.hardware.cachyos.enable (replaces the old cachyos flag in the host table).
_: {
  flake.nixosModules.hardware-cachyos =
    {
      config,
      lib,
      inputs,
      ...
    }:

    let
      cfg = config.modules.hardware.cachyos;
    in
    {
      options.modules.hardware.cachyos.enable =
        lib.mkEnableOption "the CachyOS kernel overlay (pinned build)";

      config = lib.mkIf cfg.enable {
        nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];
      };
    };
}

```

## parts/hardware/bluetooth.nix
```nix
# Bluetooth.
_: {
  flake.nixosModules.hardware-bluetooth =
    { config, lib, ... }:

    {
      config = lib.mkIf config.modules.hardware.enable {
        hardware.bluetooth = {
          enable = true;
          powerOnBoot = true;
          settings.General = {
            Experimental = true;
            ControllerMode = "dual";
          };
        };
      };
    };
}

```

## parts/hardware/default.nix
```nix
# Hardware switch: modules.hardware.enable. Off until a host sets it.
# The features (bluetooth, firmware, nvidia, ...) are their own modules in this folder.
_: {
  flake.nixosModules.hardware =
    { lib, ... }:
    {
      options.modules.hardware.enable = lib.mkEnableOption "firmware, graphics, input and Bluetooth";
    };
}

```

## parts/hardware/firmware.nix
```nix
# Firmware, graphics, input.
_: {
  flake.nixosModules.hardware-firmware =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    {
      config = lib.mkIf config.modules.hardware.enable {
        hardware.enableAllFirmware = true;
        hardware.enableRedistributableFirmware = true;
        hardware.firmware = [ pkgs.linux-firmware ];

        services.libinput.enable = true;
        hardware.graphics.enable = true;

        # Stable /dev/dri/igpu and /dev/dri/dgpu symlinks to pick a GPU by driver (e.g. niri render-drm-device).
        services.udev.extraRules = ''
          SUBSYSTEM=="drm", KERNEL=="card[0-9]*", DRIVERS=="i915", SYMLINK+="dri/igpu"
          SUBSYSTEM=="drm", KERNEL=="card[0-9]*", DRIVERS=="amdgpu", SYMLINK+="dri/igpu"
          SUBSYSTEM=="drm", KERNEL=="card[0-9]*", DRIVERS=="nvidia", SYMLINK+="dri/dgpu"
        '';
      };
    };
}

```

## parts/core/home-manager.nix
```nix
# Home Manager wiring (per-user config comes from parts/theme).
_: {
  flake.nixosModules.core-home-manager =
    { inputs, theme, ... }:

    {
      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        backupFileExtension = null;
        extraSpecialArgs = { inherit inputs theme; };
      };
    };
}

```

## parts/core/boot.nix
```nix
# Boot loader (systemd-boot) and compressed in-memory swap (zram).
_: {
  flake.nixosModules.core-boot =
    _:

    {
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      # zram: compressed in-memory swap. RAM-backed, so the effective ceiling is
      # about your RAM size.
      zramSwap = {
        enable = true;
        memoryPercent = 100;
        memoryMax = 17179869184; # 16 GiB
        algorithm = "zstd";
        priority = 100;
      };
    };
}

```

## parts/core/users.nix
```nix
# Primary user account.
_: {
  flake.nixosModules.core-users =
    { pkgs, ... }:

    {
      users.users.jano = {
        isNormalUser = true;
        description = "jano";
        shell = pkgs.zsh;
        extraGroups = [
          "wheel"
          "networkmanager"
        ];
        autoSubUidGidRange = false;
        subUidRanges = [
          {
            startUid = 100000;
            count = 100000;
          }
        ];
        subGidRanges = [
          {
            startGid = 100000;
            count = 100000;
          }
        ];
      };
    };
}

```

## parts/core/fonts.nix
```nix
# System fonts.
_: {
  flake.nixosModules.core-fonts =
    { pkgs, ... }:

    {
      fonts.packages = with pkgs; [
        nerd-fonts.jetbrains-mono
        dm-mono
        jetbrains-mono
        material-symbols
      ];
    };
}

```

## parts/core/shell.nix
```nix
# Shell (zsh + starship) and base programs.
_: {
  flake.nixosModules.core-shell =
    { lib, ... }:

    {
      programs.mtr.enable = true;
      programs.gnupg.agent = {
        enable = true;
        enableSSHSupport = true;
      };

      programs.zsh = {
        enable = true;
        enableCompletion = true;
        autosuggestions.enable = true;
        syntaxHighlighting.enable = true;
        ohMyZsh = {
          enable = true;
          plugins = [
            "git"
            "sudo"
            "web-search"
            "copyfile"
            "dirhistory"
          ];
        };
        promptInit = lib.mkForce "eval \"$(starship init zsh)\"";
        shellAliases = {
          ls = "eza --icons --group-directories-first";
          ll = "eza --icons --group-directories-first -la";
          tree = "eza --icons --tree";
          cat = "bat";
          grep = "rg";
          find = "fd";
          zz = "z";
          vim = "nvim";
          g = "git";
          ga = "git add";
          gc = "git commit";
          gp = "git push";
          gl = "git log --oneline --graph";
        };
      };

      environment.sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };
    };
}

```

## parts/core/nix.nix
```nix
# Nix daemon settings, nh (rebuilds + weekly cleanup), registry pinning and nixpkgs config.
_: {
  flake.nixosModules.core-nix =
    {
      config,
      inputs,
      lib,
      ...
    }:

    let
      flakeInputs = lib.filterAttrs (_: v: lib.isType "flake" v) inputs;
    in
    {
      nix = {
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          warn-dirty = false;
          # Faster, quieter substitution (avoids "download buffer is full" stalls).
          download-buffer-size = 536870912;
          connect-timeout = 5;
          max-jobs = "auto";
          # keep build deps alive for direnv / dev shells
          keep-outputs = true;
          keep-derivations = true;
        };
        # Weekly dedup instead of auto-optimise-store, which hardlinks on every single store write
        # and slows every build.
        optimise.automatic = true;
        # pin the registry and NIX_PATH to this flake's inputs: no re-downloading nixpkgs on `nix run`
        registry = lib.mapAttrs (_: v: { flake = v; }) (
          lib.getAttrs [ "nixpkgs" "home-manager" ] flakeInputs
        );
        nixPath = lib.mapAttrsToList (name: _: "${name}=flake:${name}") config.nix.registry;
      };

      programs.nh = {
        enable = true;
        clean = {
          enable = true;
          extraArgs = "--keep-since 30d --keep 5";
        };
        flake = "/home/jano/Proyectos/MyNixOS";
      };

      nixpkgs.config.allowUnfree = true;
    };
}

```

## parts/core/locale.nix
```nix
# Time zone, locale and console key map.
_: {
  flake.nixosModules.core-locale =
    _:

    {
      time.timeZone = "Europe/Madrid";
      i18n.defaultLocale = "es_ES.UTF-8";
      i18n.extraLocaleSettings = builtins.listToAttrs (
        map
          (n: {
            name = "LC_${n}";
            value = "es_ES.UTF-8";
          })
          [
            "ADDRESS"
            "IDENTIFICATION"
            "MEASUREMENT"
            "MONETARY"
            "NAME"
            "NUMERIC"
            "PAPER"
            "TELEPHONE"
            "TIME"
          ]
      );
      services.xserver.xkb = {
        layout = "es";
        variant = "nodeadkeys";
      };
      console.useXkbConfig = true;
    };
}

```

## parts/hosts/laptop.nix
```nix
# Laptop: Intel + NVIDIA (PRIME offload), stock kernel (CachyOS: modules.hardware.cachyos.enable, off).
# niri + Noctalia.
{ self, ... }:
{
  flake.nixosModules.host-laptop =
    { pkgs, ... }:

    {

      networking.hostName = "laptop";

      modules.hardware.enable = true;
      modules.hardware.nvidia.enable = true;
      modules.services.enable = true;
      modules.services.qmk.enable = true;
      modules.services.virtualbox.enable = true;
      modules.services.tailscale.enable = true;
      modules.theme.enable = true;
      modules.gaming.all = true;
      modules.programs.enable = true;
      modules.desktop.enable = true;
      modules.desktop.compositor = "niri";
      modules.desktop.shell = "noctalia";

      # Deskflow: this machine serves the keyboard/mouse; desktop joins.
      modules.programs.deskflow.role = "server";

      # Without this, custom substituters (e.g. from a flake's nixConfig) are
      # silently ignored for this user's builds, and the daemon just rebuilds from
      # source.
      nix.settings.trusted-users = [
        "root"
        "jano"
      ];

      programs.nyaa-si.enable = true;
      networking.firewall.allowedTCPPorts = [ 24800 ];

      # Hybrid graphics (Intel iGPU + RTX 3050): PRIME offload.
      hardware.nvidia.prime = {
        offload.enable = true;
        offload.enableOffloadCmd = true;
        intelBusId = "PCI:0:2:0";
        nvidiaBusId = "PCI:1:0:0";
      };

      modules.artcraft.enable = true;
      modules.desktop.dotfiles.enable = true;

      #Required
      environment.systemPackages = [ pkgs.xwayland-satellite ];
      system.stateVersion = "26.05";
    };

  flake.nixosConfigurations.laptop = self.lib.mkHost {
    modules = [
      "host-laptop"

      ../../hosts/laptop/hardware-configuration.nix
    ]
    ++ self.lib.commonModules
    ++ [ "theme-stylix" ];
  };
}

```

## parts/hosts/desktop.nix
```nix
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

      # Deskflow: this machine joins the laptop's keyboard/mouse server.
      modules.programs.deskflow = {
        role = "client";
        serverAddress = "laptop";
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
      "server-vikunja"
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

```

## parts/dev.nix
```nix
# Dev tooling: treefmt (nix fmt), formatting check, pre-commit hook, dev shell.
# Host builds are deliberately NOT flake checks: `nix flake check` would build both systems.
# `nix flake check --no-build` still evaluates both nixosConfigurations.
{ inputs, self, ... }:
{
  perSystem =
    { system, pkgs, ... }:
    let
      treefmt = inputs.treefmt-nix.lib.evalModule pkgs {
        projectRootFile = "flake.nix";
        programs.nixfmt.enable = true;
        programs.statix.enable = true;
        programs.deadnix.enable = true;
        settings.formatter.deadnix.options = [
          "--no-lambda-arg"
        ];
      };
      hooks = inputs.git-hooks.lib.${system}.run {
        src = self;
        hooks.treefmt = {
          enable = true;
          package = treefmt.config.build.wrapper;
        };
      };
    in
    {
      devShells.default = pkgs.mkShell {
        packages = [ treefmt.config.build.wrapper ];
        inherit (hooks) shellHook;
      };
      formatter = treefmt.config.build.wrapper;
      checks = {
        formatting = treefmt.config.build.check self;
        pre-commit = hooks;
      };
    };
}

```

## parts/dev/fullstack.nix
```nix
# Full-stack development: editors (VSCodium + Zed), compilers, Rust (cargo), language tooling, Nix tooling, nix-ld.
_: {
  flake.nixosModules.dev-fullstack =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.dev.fullstack;
    in
    {
      options.modules.dev.fullstack = lib.mkEnableOption "full-stack development tools";

      config = lib.mkIf cfg {
        environment.systemPackages = with pkgs; [
          vscodium
          zed-editor # native Wayland/Vulkan; use zed-editor-fhs if downloaded LSPs misbehave
          gcc
          gdb
          clang-tools
          cmake
          cargo
          rustc
          rustup
          ninja
          pkg-config
          python3
          ruff
          uv
          nixd
          nixfmt
        ];

        programs.direnv = {
          enable = true;
          nix-direnv.enable = true;
        };

        programs.nix-ld = {
          enable = true;
          libraries = with pkgs; [
            stdenv.cc.cc.lib
            zlib
            openssl
          ];
        };
      };
    };
}

```

## parts/dev/java.nix
```nix
# Java development: Eclipse, JDK and build tools.
_: {
  flake.nixosModules.dev-java =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.dev.java;
    in
    {
      options.modules.dev.java = lib.mkEnableOption "Java development tools (Eclipse, JDK, Maven, Gradle)";

      config = lib.mkIf cfg {
        environment.systemPackages = with pkgs; [
          eclipses.eclipse-java
          jdk25
          maven
          gradle
        ];
      };
    };
}

```

## pkgs/eq-sh/default.nix
```nix
{ lib, pkgs }:
pkgs.python3Packages.buildPythonPackage rec {
  pname = "aureli";
  version = "0.1.0";

  src = pkgs.fetchFromGitHub {
    owner = "eq-desktop";
    repo = "cli";
    rev = "v${version}";
    sha256 = "1xqm4am5narw2hzmcww528galiv5lxngjcbc785zslc2zp5nx1xi";
  };

  nativeBuildInputs = [ (with pkgs; setuptools) ];

  pyproject = true;

  meta = {
    description = "Aureli CLI (au)";
    homepage = "https://github.com/eq-desktop/cli";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.tysonz ];
    programs = with pkgs; {
      au = "au";
    };
  };
}

```

## pkgs/matugen/default.nix
```nix
{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "matugen";
  version = "4.1.0";

  src = fetchFromGitHub {
    owner = "InioX";
    repo = "matugen";
    rev = "v${version}";
    hash = "sha256-xzwMDWb6pF3oStVoS8enNhpYptxdnB1NSIO7dUH6/qk=";
  };

  cargoHash = "sha256-bfvlPiTlPQeedo+ikHXSI8NqdA5R5M7gCsgx7srYsMQ=";

  meta = {
    description = "Material you color generation tool";
    homepage = "https://github.com/InioX/matugen";
    license = lib.licenses.gpl2Plus;
    mainProgram = "matugen";
  };
}

```

## pkgs/n-cursor.nix
```nix
{ runCommandLocal }:
runCommandLocal "n-murder-drones-cursors" { } ''
  mkdir -p $out/share/icons
  cp -r ${../assets/cursors/N-Murder-Drones} $out/share/icons/N-Murder-Drones
''

```

## pkgs/mactahoe-icons.nix
```nix
{
  stdenvNoCC,
  fetchFromGitHub,
  gtk3,
}:
stdenvNoCC.mkDerivation {
  pname = "mactahoe-icon-theme";
  version = "git-839848b9a8a38a92a6936e30c4abe35cc6f2546d";
  src = fetchFromGitHub {
    owner = "vinceliuice";
    repo = "MacTahoe-icon-theme";
    rev = "839848b9a8a38a92a6936e30c4abe35cc6f2546d";
    hash = "sha256-NAahlBOYub0QlqkYStamoCbyWh+H5JG/iFm4Ws9EU3A=";
  };
  nativeBuildInputs = [ gtk3 ];
  dontDropIconThemeCache = true;
  installPhase = ''
    runHook preInstall
    patchShebangs install.sh
    mkdir -p $out/share/icons
    ./install.sh -d $out/share/icons
    runHook postInstall
  '';
}

```

## pkgs/overlay.nix
```nix
# Overlay: our own packages, available as pkgs.<name> on every host.
inputs: final: _prev: {
  nyaa-si = final.callPackage ./nyaa-si { src = inputs.nyaa-si-src; };
  sigma-file-manager = final.callPackage ./sigma-file-manager { };
  localsend-cli = final.callPackage ./localsend-cli { };
  matugen = final.callPackage ./matugen { };
}

```

## pkgs/nyaa-si/default.nix
```nix
# nyaa-si package (Go, Bubbletea TUI + anacrolix/torrent). `src` is the flake input nyaa-si-src.
{
  lib,
  buildGoModule,
  makeWrapper,
  xdg-utils,
  src,
}:

buildGoModule (finalAttrs: {
  pname = "nyaa-si";
  version = "1.0.0";
  inherit src;

  # First build fails and prints "got: sha256-...": paste that value here.
  vendorHash = "sha256-/6KAHENJDXh6NH6ckol67hX1gS9AHWPbzZ4p8VVBlV8=";

  subPackages = [ "cmd" ];
  env.CGO_ENABLED = "0";
  ldflags = [
    "-s"
    "-w"
    "-X main.Version=v${finalAttrs.version}"
  ];

  doCheck = false;

  nativeBuildInputs = [ makeWrapper ];

  # The binary is built from ./cmd, so Go names it "cmd".
  postInstall = ''
    mv $out/bin/cmd $out/bin/nyaa-si
    wrapProgram $out/bin/nyaa-si --suffix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  meta = {
    description = "nyaa.si TUI explorer and BitTorrent client with optional WireGuard";
    homepage = "https://codeberg.org/madLinux/nyaa-si";
    license = lib.licenses.mit;
    mainProgram = "nyaa-si";
  };
})

```

## pkgs/sigma-file-manager/default.nix
```nix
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

```

## pkgs/localsend-cli/default.nix
```nix
{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "localsend-cli";
  version = "1.18.2";

  src = fetchFromGitHub {
    owner = "localsend";
    repo = "localsend";
    rev = "v${version}";
    hash = "sha256-hP4whBkBQ/FEnUOjgeC+HIzrWhtbME6HGxmwwvTSSeI=";
  };

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
  };

  cargoBuildFlags = [
    "-p"
    "localsend-cli"
  ];
  cargoTestFlags = [
    "-p"
    "localsend-cli"
  ];

  meta = {
    description = "LocalSend CLI (official)";
    homepage = "https://github.com/localsend/localsend";
    license = lib.licenses.asl20;
    mainProgram = "localsend-cli";
  };
}

```
