{ config, pkgs, pkgs-stable, lib, ... }:

{
  networking.hostName = config.mine.machine.name; # Define your hostname.
  networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Set your time zone.
  time.timeZone = "Asia/Shanghai";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://127.0.0.1:7890/";
  networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain,mirrors.tuna.tsinghua.edu.cn";

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;
  networking.firewall = {
    # enable = true;
    # allowedTCPPorts = [ 22 8080 ];
    enable = false;
  };

  services.tailscale = {
    enable = true;
    # close MagicDNS
    extraSetFlags = [ "--accept-dns=false" ];
  };
  /*
  networking.firewall.extraCommands = ''
    # 限制每个 IP 对 8080 的最大连接数为 3
    iptables -A INPUT -p tcp --dport 8080 -m connlimit --connlimit-above 3 -j REJECT
  '';

  networking.firewall.extraStopCommands = ''
    # 清理规则
    iptables -D INPUT -p tcp --dport 8080 -m connlimit --connlimit-above 3 -j REJECT || true
  '';*/
}
