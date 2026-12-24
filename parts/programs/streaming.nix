# Native streaming clients: YouTFast (YouTube), Pipeline (YouTube + PeerTube), Rustle (YouTube Music), Sonora (music).
# Sonora opens a hidden WebKit page for some YouTube Music tracks, so it has its own switch.
{ inputs, ... }:
{
  flake.nixosModules.programs-streaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.modules.programs.streaming;
      system = pkgs.stdenv.hostPlatform.system;
      unstable = inputs.nixpkgs-unstable.legacyPackages.${system};

      # YouTFast needs a newer rustc and libmpv than the stable channel.
      youtfast = unstable.rustPlatform.buildRustPackage {
        pname = "youtfast";
        version = "0.14.0";
        src = inputs.youtfast-src;

        cargoLock = {
          lockFile = "${inputs.youtfast-src}/Cargo.lock";
          allowBuiltinFetchGit = true;
        };
        cargoBuildFlags = [
          "-p"
          "youtfast"
        ];
        doCheck = false;

        nativeBuildInputs = with unstable; [
          pkg-config
          makeWrapper
        ];
        buildInputs = with unstable; [
          mpv-unwrapped
          openssl
          libxkbcommon
          wayland
          libglvnd
          fontconfig
        ];

        postInstall = ''
          install -Dm644 packaging/applications/youtfast.desktop $out/share/applications/youtfast.desktop
          install -Dm644 packaging/icons/youtfast.svg $out/share/icons/hicolor/scalable/apps/youtfast.svg
        '';
        # Window and GL libraries are opened at runtime, not linked.
        postFixup = ''
          wrapProgram $out/bin/youtfast \
            --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib \
            --prefix LD_LIBRARY_PATH : ${
              lib.makeLibraryPath (
                with unstable;
                [
                  libxkbcommon
                  wayland
                  fontconfig
                  libx11
                  libxcursor
                  libxi
                ]
              )
            } \
            --prefix PATH : ${
              lib.makeBinPath (
                with unstable;
                [
                  yt-dlp
                  deno
                ]
              )
            }
        '';
        meta.mainProgram = "youtfast";
      };

      rustle = unstable.rustPlatform.buildRustPackage {
        pname = "rustle";
        version = "0.2.0";
        src = inputs.rustle-src;
        cargoLock.lockFile = "${inputs.rustle-src}/Cargo.lock";
        cargoBuildFlags = [
          "-p"
          "rustle"
        ];
        doCheck = false;

        # libopus is built from source by cmake.
        nativeBuildInputs = with unstable; [
          cmake
          pkg-config
          makeWrapper
        ];
        buildInputs = with unstable; [
          alsa-lib
          dbus
          sqlite
        ];

        postInstall = ''
          install -Dm644 packaging/rustle.desktop $out/share/applications/rustle.desktop
          install -Dm644 packaging/rustle.svg $out/share/icons/hicolor/scalable/apps/rustle.svg
        '';
        postFixup = ''
          wrapProgram $out/bin/rustle \
            --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib \
            --prefix LD_LIBRARY_PATH : ${
              lib.makeLibraryPath (
                with unstable;
                [
                  libxkbcommon
                  wayland
                  vulkan-loader
                  fontconfig
                  libx11
                  libxcursor
                  libxi
                ]
              )
            }
        '';
        meta.mainProgram = "rustle";
      };
    in
    {
      options.modules.programs.streaming = {
        enable = lib.mkEnableOption "YouTFast and Pipeline";
        sonora = lib.mkEnableOption "Sonora music client";
        rustle = lib.mkEnableOption "Rustle YouTube Music client";
        ytmrs = lib.mkEnableOption "ytm-rs YouTube Music client";
      };

      config = lib.mkMerge [
        # Always set, so the cache is already trusted when Sonora gets switched on.
        {
          nix.settings = {
            extra-substituters = [ "https://sonora.cachix.org" ];
            extra-trusted-public-keys = [
              "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
            ];
          };
        }
        (lib.mkIf cfg.enable {
          environment.systemPackages = [
            youtfast
            pkgs.pipeline
          ];
        })
        (lib.mkIf cfg.rustle {
          environment.systemPackages = [ rustle ];
        })
        (lib.mkIf cfg.ytmrs {
          environment.systemPackages = [
            (inputs.ytmrs.packages.${system}.default.overrideAttrs (old: {
              # NVIDIA GL driver lives here on NixOS.
              preFixup = old.preFixup + ''
                gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : /run/opengl-driver/lib)
              '';
            }))
          ];
        })
        (lib.mkIf cfg.sonora {
          environment.systemPackages = [ inputs.sonora.packages.${system}.default ];
        })
      ];
    };
}
