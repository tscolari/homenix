{
  pkgs,
  lib,
  config,
  ...
}:

with lib;

let

  cfg = config.programs.homenix.zsh;

in
{

  config = mkIf (config.programs.homenix.enable && cfg.enable) {
    home = {
      sessionPath = [
        "$HOME/.local/bin"
        "$HOME/.npm-global/bin"
      ];

      sessionVariables = {
        VISUAL = lib.mkDefault "nvim";

        GREP_COLOR = "1;33";

        PATH = "$HOME/go/bin:$PATH";

        GOPATH = "$HOME/go:$GOPATH";
        GO111MODULE = "on";
        GOPRIVATE = "github.com/redpanda-data,github.com/tscolari";
        GOTMPDIR = "/tmp";

        NPM_CONFIG_PREFIX = "$HOME/.npm-global";

        SOFTHSM2_PATH = "${pkgs.softhsm}/lib/softhsm/libsofthsm2.so";
      } // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        ELECTRON_DISABLE_SANDBOX = "1";
        ELECTRON_OZONE_PLATFORM_HINT = "wayland";
      };

      activation.zshCreatePaths = (
        lib.hm.dag.entryAfter
          [
            "setupHomenixConfigFolder"
          ]
          ''
            mkdir -p /tmp/go
          ''
      );
    };

    programs.zsh.sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      XDG_DATA_DIRS = "$XDG_DATA_DIRS:/var/lib/flatpak/exports/share:$HOME/.local/share/flatpak/exports/share";

      # SSH_AUTH_SOCK = "$XDG_RUNTIME_DIR/gcr/ssh";

      NIX_LD_LIBRARY_PATH = lib.makeLibraryPath [
        pkgs.stdenv.cc.cc
      ];

      NIX_LD = builtins.readFile "${pkgs.stdenv.cc}/nix-support/dynamic-linker";
    };
  };
}
