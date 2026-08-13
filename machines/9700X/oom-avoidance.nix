{ lib, pkgs, ... }:

{
  systemd.slices.user.sliceConfig = {
    MemoryHigh = "75%";
    MemoryMax = "85%";
  };

  networking.firewall.allowedTCPPorts = lib.mkAfter [ 2222 ];

  environment.etc."ssh/rescue_authorized_keys/root" = {
    mode = "0444";
    text = ''
      ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKf4P/hyFQiCRjnQTFPdCx4Hxjdpx68L9uij53fwryxM
      ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKq7V03NNItRGotgIeNq6dGoupC7iA5vaMtuPzdYGrCl
      # ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBEhGZ/VrQJxepRxTV41dP+o7JuVoZsZ78qjLxlbFemi
    '';
  };

  # 给 rescue-sshd 单独做一个 PAM service。
  # 重点：这里没有 pam_systemd.so，所以不会创建 logind session，
  # 也就不会把 shell 移到 user.slice/user-0.slice/session-*.scope。
  security.pam.services.rescue-sshd.text = ''
    auth      required  ${pkgs.pam}/lib/security/pam_unix.so
    account   required  ${pkgs.pam}/lib/security/pam_unix.so
    password  required  ${pkgs.pam}/lib/security/pam_unix.so
    session   required  ${pkgs.pam}/lib/security/pam_unix.so
  '';

  environment.etc."ssh/sshd_config_rescue" = {
    mode = "0444";
    text = ''
      Port 2222
      ListenAddress 0.0.0.0
      ListenAddress ::

      HostKey /etc/ssh/ssh_host_ed25519_key
      HostKey /etc/ssh/ssh_host_rsa_key

      PidFile /run/rescue-sshd.pid

      AllowUsers root
      PermitRootLogin yes

      PubkeyAuthentication yes

      # 不走 OpenSSH 自己的 password 验证。
      # 密码阶段交给 PAM 的 keyboard-interactive。
      PasswordAuthentication no
      KbdInteractiveAuthentication yes

      # 先公钥，再 PAM 密码。
      AuthenticationMethods publickey,keyboard-interactive:pam

      AuthorizedKeysFile /etc/ssh/rescue_authorized_keys/%u

      # 现在打开 PAM，但指定我们自己的 PAM service。
      UsePAM yes
      PAMServiceName rescue-sshd

      X11Forwarding no
      AllowTcpForwarding no
      AllowAgentForwarding no
      PermitTunnel no
      PermitTTY yes

      UseDNS no
      PrintMotd no
    '';
  };

  systemd.services.rescue-sshd = {
    description = "Rescue OpenSSH server outside user.slice";
    wantedBy = [ "multi-user.target" ];

    after = [ "network.target" "sshd.service" ];
    wants = [ "network.target" ];

    serviceConfig = {
      Type = "simple";
      Slice = "system.slice";

      ExecStart = "${pkgs.openssh}/bin/sshd -D -e -f /etc/ssh/sshd_config_rescue";

      Restart = "always";
      RestartSec = "2s";

      OOMScoreAdjust = "-900";
      Delegate = false;
    };
  };
}