{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let

  cfg = config.programs.homenix.hyprland;

  isNixOS = config.programs.homenix.isNixOS;

  nixGLWrapIfReq = pkg: if config.lib ? nixGL then config.lib.nixGL.wrap pkg else pkg;

  # Helper to create a graphical session service
  mkGraphicalService =
    {
      description,
      execStart,
      restartPolicy ? "on-failure",
      extraConfig ? { },
    }:
    {
      Unit = {
        Description = description;
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = execStart;
        Restart = restartPolicy;
        PassEnvironment = [
          "PATH"
          "LD_LIBRARY_PATH"
          "LIBGL_DRIVERS_PATH"
          "GBM_BACKENDS_PATH"
          "LIBVA_DRIVERS_PATH"
          "__EGL_VENDOR_LIBRARY_FILENAMES"
        ];
      }
      // extraConfig;
      Install = {
        WantedBy = [ "graphical-session.target" ];
      };
    };

in
{

  config = mkIf (config.programs.homenix.enable && cfg.enable) {

    programs.ags.enable = true;

    # =========================================================================
    # Home-manager managed services (use built-in modules where available)
    # =========================================================================
    services = {
      network-manager-applet.enable = true;

      # Clipboard manager - home-manager has built-in support
      cliphist = {
        enable = true;
        allowImages = true;
        # extraOptions = [ "-max-items" "25" ]; # Add if supported in your HM version
      };
    };

    # =========================================================================
    # Custom systemd user services for apps that don't have HM modules
    # =========================================================================
    # Suppress the networkmanagerapplet package's own XDG autostart entry so it
    # doesn't launch a second, plain (XEmbed) nm-applet. nm-applet is
    # single-instance, so a racing plain launcher can win the instance lock and
    # break the SNI icon provided by the --indicator service below.
    xdg.configFile."autostart/nm-applet.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';

    systemd.user.services = {

      # nm-applet: emit a native StatusNotifierItem (--indicator) so it docks
      # directly into waybar's tray. The HM module runs plain `nm-applet`, which
      # relies on a legacy XEmbed->SNI bridge that we no longer run.
      network-manager-applet.Service.ExecStart =
        mkForce "${pkgs.networkmanagerapplet}/bin/nm-applet --indicator";

      # Waybar - Status bar.
      # This is only necessary for non-nixos systems.
      waybar = mkIf (!isNixOS) (mkGraphicalService {
        description = "Highly customizable Wayland bar";
        execStart = "${nixGLWrapIfReq pkgs.waybar}/bin/waybar";
      });

      # # fcitx5 - Input method framework
      # fcitx5 = mkIf (!isNixOS) (mkGraphicalService {
      #   description = "Fcitx5 Input Method";
      #   execStart = "${pkgs.fcitx5}/bin/fcitx5";
      #   extraConfig = {
      #     Type = "dbus";
      #     BusName = "org.fcitx.Fcitx5";
      #   };
      # });

      # Swaybg - Wallpaper
      swaybg = {
        Unit = {
          Description = "Wayland wallpaper daemon";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${nixGLWrapIfReq pkgs.swaybg}/bin/swaybg -i %h/.config/homenix/current/background -m fill";
          Restart = "on-failure";
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      # Synology Drive client - multi-forks; track via its PID file.
      # Not shipped for aarch64-linux (vendor binary, x86_64-linux/darwin
      # only) - skip the whole service there instead of forcing evaluation
      # of an unavailable package.
      synology-drive = mkIf (lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.unstable.synology-drive-client) {
        Unit = {
          Description = "Synology Drive Client";
          After = [
            "graphical-session.target"
            "waybar.service"
          ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          # The launcher copies its patched binaries to ~/.SynologyDrive and only
          # refreshes them when the version number changes. After a rebuild of the
          # same version they still point at old store paths, and break once those
          # are garbage-collected. Drop a copy that came from another store path;
          # the launcher reinstalls it. User data (data/) is not touched.
          ExecStartPre = pkgs.writeShellScript "synology-drive-drop-stale-app" ''
            app="$HOME/.SynologyDrive/SynologyDrive.app"
            if [ -d "$app" ] && ! ${pkgs.gnugrep}/bin/grep -qF "${pkgs.unstable.synology-drive-client}" "$app/bin/cloud-drive-ui"; then
              echo "Removing stale Synology Drive app copy: $app"
              ${pkgs.coreutils}/bin/rm -rf "$app"
            fi
          '';
          ExecStart = "${pkgs.unstable.synology-drive-client}/bin/synology-drive";
          ExecStop = "${pkgs.unstable.synology-drive-client}/bin/synology-drive stop";
          # Bundled Qt5 has no wayland plugin and overflows font sizes from HiDPI scale hints via XWayland.
          Environment = [
            "QT_QPA_PLATFORM=xcb"
            "QT_AUTO_SCREEN_SCALE_FACTOR=0"
            "QT_FONT_DPI=96"
          ];
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      # Evolution alarm notifications (GNOME Calendar)
      # Note: This uses system path since it's likely from Ubuntu packages
      evolution-alarm-notify = {
        Unit = {
          Description = "Evolution Calendar Alarm Notifications";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart =
            if isNixOS then
              "${pkgs.evolution-data-server}/libexec/evolution-alarm-notify"
            else
              "/usr/libexec/evolution-data-server/evolution-alarm-notify";

          Restart = "on-failure";
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };

    # =========================================================================
    # Custom target for grouping all Hyprland session apps (optional)
    # This allows you to start/stop all apps with one command:
    #   systemctl --user start hyprland-apps.target
    #   systemctl --user stop hyprland-apps.target
    # =========================================================================
    systemd.user.targets.hyprland-apps = {
      Unit = {
        Description = "Hyprland Desktop Applications";
        After = [ "graphical-session.target" ];
        BindsTo = [ "graphical-session.target" ];
      };
    };

    # xdg.portal = mkIf isNixOS {
    #   enable = lib.mkForce true;
    #   extraPortals = with pkgs; [
    #     xdg-desktop-portal-gtk
    #     xdg-desktop-portal-hyprland
    #   ];
    #   config = {
    #     common = {
    #       default = [ "gtk" ];
    #     };
    #     hyprland = {
    #       default = [
    #         "gtk"
    #         "hyprland"
    #       ];
    #       "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
    #       "org.freedesktop.impl.portal.Print" = [ "gtk" ];
    #     };
    #   };
    # };

    # # On Ubuntu, we configure portals but don't install them via Nix
    # xdg.configFile."xdg-desktop-portal/portals.conf" = mkIf (!isNixOS) {
    #   text = ''
    #     [preferred]
    #     default=gtk
    #     org.freedesktop.impl.portal.FileChooser=gtk
    #     org.freedesktop.impl.portal.Print=gtk
    #   '';
    # };

    # xdg.configFile."xdg-desktop-portal/hyprland-portals.conf" = mkIf (!isNixOS) {
    #   text = ''
    #     [preferred]
    #     default=gtk;hyprland
    #     org.freedesktop.impl.portal.FileChooser=gtk
    #     org.freedesktop.impl.portal.Print=gtk
    #   '';
    # };

    home.activation.xdgDesktopWarning = mkIf (!isNixOS) (
      lib.hm.dag.entryAfter
        [
          "setupHomenixConfigFolder"
        ]
        ''
          echo "=========================="
          echo "You might want to manually install xdg-desktop-portal-*:"
          echo "sudo apt install xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-hyprland"
          echo "=========================="
        ''
    );
  };
}
