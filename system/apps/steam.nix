{ config, pkgs, lib, ... }:

let
  patchedBubblewrap = pkgs.callPackage ../pkgs/patchedBubblewrap.nix { };

  patchedBuildFHSEnv = pkgs.buildFHSEnv.override {
    bubblewrap = patchedBubblewrap;
  };
in
{
  programs.steam = lib.mkIf config.mine.machine.gaming-user.enable {
    enable = true;
    package = lib.mkIf config.mine.machine.store1771 (pkgs.steam.override {
      buildFHSEnv = patchedBuildFHSEnv;
    });
  };
}
