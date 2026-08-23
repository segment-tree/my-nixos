{inputs, pkgs, lib, ...}:

{
  imports =
    [ # Include the results of the hardware scan.
      inputs.nixos-apple-silicon.nixosModules.apple-silicon-support
      ./hardware-configuration.nix
      # ../../system
      # ./longan-nano-usbip.nix
    ];
  #custom settings are here:
  mine.machine.name = "nixple";
  mine.machine.isAsahi = true;
  mine.machine.softwares.uncommonSoftware.InstallLevel = 4; # macbook do not have enough storage.

  # 使用 9700X 作为远程 builder
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      hostName = "100.101.101.101"; # 9700x (tailscale)
      protocol = "ssh-ng";
      systems = [ "aarch64-linux" "x86_64-linux" ];
      sshUser = "me";
      sshKey = "/home/me/.ssh/id_rsa";
      maxJobs = 8;
      speedFactor = 1;
      supportedFeatures = [ "big-parallel" ];
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUc3bi83VE1SYkFsaXFWRkV2OFRoN291WFFUN1E5cWQ0VmV1ckoxYXVJdkw=";
    }
  ];

  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  # boot.loader.systemd-boot.graceful = true;  # 用于解决如 Failed to create EFI Boot variable entry: Read-only file system 的报错

  ### cross compile
  boot.binfmt.emulatedSystems = [ "x86_64-linux" "i386-linux" ];
  
  hardware.asahi = {
    setupAsahiSound = true;
    peripheralFirmwareDirectory = ./firmware;
    # withRust = true;
    # useExperimentalGPUDriver = true;
  };
  hardware.graphics.enable = true;
  
  swapDevices = [ {
    device = "/var/lib/swapfile";
    size = 12*1024;
  } ];
  boot.kernelParams = [
    "zswap.enabled=1"
    "zswap.compressor=zstd"
    "zswap.zpool=zsmalloc"
    "zswap.max_pool_percent=50"
  ];
  # zramSwap.enable = true;
  # see https://github.com/tpwrules/nixos-apple-silicon/issues/253  https://www.reddit.com/r/AsahiLinux/comments/1gy0t86/psa_transitioning_from_zramswap_to_zswap/
  
  services.keyd.keyboards.default = {
    extraConfig = ''
      [main]
      fn=layer(control)
      leftcontrol=layer(fn)
    '';
  };

  environment.systemPackages = with pkgs; [
    moonlight-qt
  ];
}
