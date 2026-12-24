{
  config,
  pkgs,
  lib,
  ...
}:

with lib;

let

  cfg = config.programs.homenix.packages;

in

{
  config = mkIf (cfg.enable && config.programs.homenix.enable && !pkgs.stdenv.hostPlatform.isLinux) {
    home.packages = with pkgs; [
      maccy # clipboard manager — configure shortcut and history via app preferences
      choose-gui # "rofi" equivalent
      (lib.hiPrio llvmPackages.clang)
      fish
      pinentry_mac
      swift
    ];

    # Nix owns the Firefox bundle. Its built-in updater rewrites the copy in
    # ~/Applications/Home Manager Apps, and the next switch puts the older nix
    # build back, which leaves a profile Firefox refuses to open. A user-domain
    # policy keeps Mozilla's signed bundle untouched.
    targets.darwin.defaults."org.mozilla.firefox" = mkIf (!cfg.skipFirefox) {
      EnterprisePoliciesEnabled = true;
      DisableAppUpdate = true;
    };
  };
}
