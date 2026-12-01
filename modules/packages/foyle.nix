{
  config,
  pkgs,
  lib,
  ...
}:

with lib;

# foyle archives a worktree's agent sessions as markdown. Installed from
# foyle's own flake via homenix.overlays.default, and wired into worktool as a
# global pre-end hook so `work end` archives before it deletes anything.

let

  cfg = config.programs.homenix.packages.foyle;

  enabled = config.programs.homenix.enable && cfg.enable;

  # The hook calls foyle by store path: worktool aborts `work end` on any
  # non-zero pre-end, even with --force, so a foyle missing from the hook's
  # PATH would block every end.
  foyleBin = "${pkgs.foyle}/bin/foyle";

in

{

  options.programs.homenix.packages.foyle = {
    enable = mkOption {
      type = types.bool;
      default = config.programs.homenix.enableAllByDefault;
      description = "Install foyle and its worktool pre-end hook";
    };

    dest = mkOption {
      type = types.str;
      default = "~/.local/share/llm-archive";
      description = ''
        Where archives are written (foyle's `dest`). Must be absolute after
        `~` expansion. The default is a symlink into the Drive folder, kept
        out of this repo because the Drive path holds the account email.
      '';
    };

    worktoolHook = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Write ~/.config/work/hooks/pre-end, which runs `foyle archive` for
        every workspace when `work end` runs.
      '';
    };
  };

  config = mkIf enabled {
    home.packages = [ pkgs.foyle ];

    xdg.configFile."foyle/config".text = ''
      dest=${cfg.dest}
    '';

    xdg.configFile."work/hooks/pre-end" = mkIf cfg.worktoolHook {
      executable = true;
      text = ''
        #!/bin/sh
        # worktool global pre-end hook, written by homenix: archive the
        # workspace's agent sessions before `work end` deletes it. The
        # destination comes from ~/.config/foyle/config.
        set -eu

        # worktool leaves empty WORK_* variables out: WORK_BRANCH is unset
        # when `end` can't find the branch.
        set -- archive \
        	--worktree "$WORK_PATH" \
        	--repo "$(basename "$WORK_REPO")" \
        	--branch "''${WORK_BRANCH:-}"
        [ "''${WORK_DRY_RUN:-}" = 1 ] && set -- "$@" --dry-run
        [ "''${WORK_FORCE:-}" = 1 ] && set -- "$@" --force

        exec ${foyleBin} "$@"
      '';
    };
  };
}
