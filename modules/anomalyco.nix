{ hex, ... }:
{
  # Anomaly Co software
  imports = [ hex.homeManagerModules.hex ];

  programs.hex = {
    enable = true;
  };
}
