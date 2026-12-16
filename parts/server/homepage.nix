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
          allowedHosts = "${host},${host}:${toString port},localhost:${toString port},127.0.0.1:${toString port}";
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
                  href = "http://${host}:8096";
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
                  href = "http://${host}:5055";
                  description = "Request movies and shows";
                  icon = "jellyseerr.png";
                  siteMonitor = "${local}:5055";
                  widget = {
                    type = "jellyseerr";
                    url = "${local}:5055";
                    key = "{{HOMEPAGE_VAR_JELLYSEERR_KEY}}";
                  };
                })
                (svc "Navidrome" {
                  href = "http://${host}:4533";
                  description = "Music streaming (Subsonic)";
                  icon = "navidrome.png";
                  siteMonitor = "${local}:4533";
                })
              ];
            }
            {
              "Automation" = [
                (svc "Sonarr" {
                  href = "http://${host}:8989";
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
                  href = "http://${host}:7878";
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
                  href = "http://${host}:9696";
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
                  href = "http://${host}:8686";
                  description = "Music";
                  icon = "lidarr.png";
                  siteMonitor = "${local}:8686";
                })
                (svc "Bazarr" {
                  href = "http://${host}:6767";
                  description = "Subtitles";
                  icon = "bazarr.png";
                  siteMonitor = "${local}:6767";
                })
                (svc "qBittorrent" {
                  href = "http://${host}:8112";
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
