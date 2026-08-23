# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running `nixos-help`).

{ config, pkgs, inputs, lib, ... }:

{
  imports = [
    ./core
    ./display
    ./network
    ./apps
    ./options.nix
    ./sops.nix
    # ./users
    inputs.sops-nix.nixosModules.sops
    inputs.nur.modules.nixos.default
  ];
  
  # users.groups.plugdev = {}; # don't know if needed.

  programs.fish.enable = true;
  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.me = {
    shell = pkgs.fish;
    # Capability Reminder:
    # for vscode-server, the client needs to modify remote.SSH.useLocalServer to false in settings.json.
    isNormalUser = true;
    extraGroups = [ "wheel" "plugdev" ]; # Enable ‘sudo’ for the user.
    packages = with pkgs; [
      firefox
      tree
      gcc gdb
    ];
    linger = true; # main user, and includes necessary systemd services clash-meta
  };

  users.users.gaming = lib.mkIf config.mine.machine.gaming-user.enable {
    isNormalUser = true;
    extraGroups = [];
    packages = with pkgs; [];
  };
  programs.steam.enable = config.mine.machine.gaming-user.enable;

  users.users.server = lib.mkIf config.mine.machine.asServer.enable {
    isNormalUser = true;
    extraGroups = [];
    packages = with pkgs; [];
    linger = true;
  };

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    # see ./app/default.nix
  ];
  
  # nixpkgs.config.firefox.enableGnomeExtensions = true; # not well
  services.gnome.gnome-browser-connector.enable = true;
  #####
  
  services.printing.enable = true;

  hardware.printers.ensurePrinters = [
    {
      name = "Panasonic_KX-MB2138CN";
      description = "Panasonic KX-MB2138CN";
      location = "SIST 1B-203";
      model = "everywhere";
      deviceUri = "ipp://10.11.12.13:631/printers/Panasonic_KX-MB2138CN";
    }
  ];

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true; # no flake support

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "23.05"; # Did you read the comment?
  
}

