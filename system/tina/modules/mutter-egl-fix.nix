{ ... }: {
  # Work around GNOME Shell crashing on startup with the NVIDIA 580 driver.
  # https://github.com/NixOS/nixpkgs/issues/587731
  # https://gitlab.gnome.org/GNOME/mutter/-/work_items/5204
  nixpkgs.overlays = [
    (final: prev: {
      mutter = prev.mutter.overrideAttrs (prevAttrs: {
        patches =
          (prevAttrs.patches or [ ]) ++ [
            (final.fetchpatch2 {
              url = "https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5470.patch";
              hash = "sha256-owZpXpWlK5pQ1vAfcFgq7I0xyxw3249ZjRdeH9MM5mE=";
            })
          ];
      });
    })
  ];
}
