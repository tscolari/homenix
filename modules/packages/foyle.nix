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

  # Unset options are left out, so foyle's own defaults apply.
  configLines = [
    "dest=${cfg.dest}"
  ]
  ++ optional (cfg.path != null) "path=${cfg.path}"
  ++ optional (cfg.remote != null) "remote=${cfg.remote}"
  ++ optional (cfg.frontmatter != null) "frontmatter=frontmatter.yaml";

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

    # path, remote and frontmatter need a foyle with template support: older
    # foyle rejects unknown config keys, so every archive would fail.
    path = mkOption {
      type = types.nullOr types.str;
      default = "{{.remote.name | default .repo}}/{{.ticket}}";
      description = ''
        Template for the archive folder under `dest` (foyle's `path`). Null
        leaves it out, and foyle uses `{{.repo}}/{{.ticket}}`.
      '';
    };

    remote = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = ''
        The git remote whose URL feeds the templates' `.remote` (foyle's
        `remote`). Null leaves it out, and foyle uses `origin`.
      '';
    };

    frontmatter = mkOption {
      type = types.nullOr types.attrs;
      default = {
        Origin = "[[{{.remote.name | default .repo}} {{.ticket}}]]";
        "Created At" = "[[{{.archived | date \"2006-01-02\"}}]]";
        Tags = [ "llm-archive" ];
      };
      description = ''
        Extra frontmatter keys, whose string values are foyle templates.
        Written to ~/.config/foyle/frontmatter.yaml, which the config points
        at. Null leaves foyle's frontmatter as it is.
      '';
    };
  };

  config = mkIf enabled {
    home.packages = [ pkgs.foyle ];

    xdg.configFile."foyle/config".text = concatLines configLines;

    xdg.configFile."foyle/frontmatter.yaml" = mkIf (cfg.frontmatter != null) {
      source = (pkgs.formats.yaml { }).generate "foyle-frontmatter.yaml" cfg.frontmatter;
    };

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
        	--repo-dir "$WORK_REPO" \
        	--branch "''${WORK_BRANCH:-}"
        [ "''${WORK_DRY_RUN:-}" = 1 ] && set -- "$@" --dry-run
        [ "''${WORK_FORCE:-}" = 1 ] && set -- "$@" --force

        exec ${foyleBin} "$@"
      '';
    };
  };
}
