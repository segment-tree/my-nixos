{ ... }:

{
  sops.defaultSopsFile = ../secrets.yaml;
  sops.age.keyFile = "/home/me/.config/sops/age/keys.txt";
}
