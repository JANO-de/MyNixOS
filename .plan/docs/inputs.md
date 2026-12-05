# Flake inputs

| Input | What | Used by | Policy |
|-------|------|---------|--------|
| nixpkgs | `nixos-26.05` | everything | base |
| home-manager | `release-26.05` | `parts/lib.nix`, `parts/desktop/dotfiles.nix` | follows nixpkgs |
| stylix | theming | `parts/lib.nix`, `parts/theme/stylix.nix` | `release-26.05`, follows nixpkgs |
| niri-flake | niri compositor | `parts/desktop/compositor.nix`, `parts/lib.nix` | pinned rev, follows nixpkgs |
| noctalia | desktop shell | `parts/desktop/shell.nix`, `parts/lib.nix` | own nixpkgs |
| nix-gaming | Steam platform optimizations | `parts/lib.nix`, `parts/gaming.nix` | follows nixpkgs |
| nix-cachyos-kernel | CachyOS kernel overlay | `parts/hardware/cachyos.nix` (option off) | pinned rev, do not override its nixpkgs |
| forge | OpenCode terminal UI | `parts/lib.nix`, `parts/programs/lean.nix` | follows nixpkgs |
| viu, spicetify-nix, serein | apps | `parts/programs/` | follow nixpkgs
| ytm-player | app | `parts/programs/` | own nixpkgs: needs newer dbus-fast / ytmusicapi than 26.05 | |
| zen-browser | browser | `parts/programs/` | follows nixpkgs |
| nyaa-si-src | plain source (`flake = false`) | `pkgs/overlay.nix`, `parts/packages.nix` | packaged in `pkgs/` |
| flake-parts, import-tree | flake structure | `flake.nix` | n/a |
| treefmt-nix, git-hooks | formatter, lint, pre-commit | `parts/dev.nix` | follow nixpkgs |

Removed: mangowc (compositor), the old shells and the `chronos` / `classwork` local-path inputs.
