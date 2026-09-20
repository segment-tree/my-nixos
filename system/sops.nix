{ pkgs, ... }:

{
  sops.defaultSopsFile = ../secrets.yaml;
  sops.age.keyFile = "/home/me/.config/sops/age/keys.txt";
  environment.systemPackages = [ pkgs.age pkgs.sops ];
  sops.useSystemdActivation = true;
}
