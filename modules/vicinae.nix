{ pkgs, ... }:
let
  # Vicinae's GNOME integration (clipboard history + window management) lives in
  # a GNOME Shell extension. nixpkgs packages an older revision (v14) that
  # predates GNOME Shell 51 support, so install the upstream release directly.
  vicinaeGnomeExtension = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "gnome-shell-extension-vicinae";
    version = "1.8.1";

    src = pkgs.fetchurl {
      url = "https://github.com/vicinaehq/gnome-extension/releases/download/v${finalAttrs.version}/vicinae%40dagimg-dot.shell-extension-v${finalAttrs.version}.zip";
      hash = "sha256-i6xIVADcFn7/sYnxd18A0IOjS1dOYbnJpBZzRcr+gp4=";
    };

    nativeBuildInputs = [ pkgs.glib.dev pkgs.unzip ];

    unpackPhase = ''
      runHook preUnpack
      mkdir -p source
      unzip -q "$src" -d source
      cd source
      runHook postUnpack
    '';

    buildPhase = ''
      runHook preBuild
      glib-compile-schemas --strict schemas
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/share/gnome-shell/extensions/vicinae@dagimg-dot"
      cp -r ./. "$out/share/gnome-shell/extensions/vicinae@dagimg-dot/"
      runHook postInstall
    '';

    meta = {
      description = "GNOME Shell extension exposing Vicinae clipboard and window management APIs";
      homepage = "https://github.com/vicinaehq/gnome-extension";
      license = pkgs.lib.licenses.mit;
      platforms = pkgs.lib.platforms.linux;
    };
  });
in
{
  home.packages = [ vicinaeGnomeExtension ];

  programs.vicinae = {
    enable = true;
    systemd = {
      enable = true;
      autoStart = true;
    };
    settings = {
      close_on_focus_loss = true;
      favicon_service = "twenty";
      search_files_in_root = false;
      theme = {
        light = {
          name = "catppuccin-mocha";
          icon_theme = "default";
        };
        dark = {
          name = "catppuccin-mocha";
          icon_theme = "default";
        };
      };
      launcher_window.opacity = 0.9;
    };
  };
}
