{ config, ... }:
{
  # Virtual V4L2 camera used by scrcpy (see modules/andcam.nix in home-manager).
  boot.kernelModules = [ "v4l2loopback" ];
  boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
  boot.extraModprobeConfig = ''
    options v4l2loopback exclusive_caps=1 video_nr=10 card_label="Android Virtual Camera"
  '';
}
