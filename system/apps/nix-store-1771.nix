{ config, pkgs, lib, ... }:

lib.mkIf config.mine.machine.store1771 {
  # 1. 利用 systemd.paths (底层为 inotify) 实时监控 /nix/store
  systemd.paths.nix-store-chmod = {
    description = "Watch /nix/store for permission resets by nix-daemon";
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      PathChanged = "/nix/store";
    };
  };

  # 2. 一旦被触发，在独立的挂载命名空间内将权限改回 1771
  systemd.services.nix-store-chmod = {
    description = "Enforce 1771 permissions on /nix/store in an isolated mount namespace";
    # 设为无限次触发，防止你连续大批量构建软件包时触发 systemd 的默认频率限制 (5次/10秒)
    unitConfig.StartLimitIntervalSec = 0;

    serviceConfig = {
      Type = "oneshot";
      # 核心：由 systemd 直接提供隔离的 Mount Namespace (等同于 unshare -m)
      # 里面的 remount,rw 绝对不会影响外部主系统的 ro 状态！
      PrivateMounts = true;

      ExecStart = pkgs.writeShellScript "enforce-nix-store-1771" ''
        # 必须先判断当前权限！如果已经是 1771 则立刻退出，防止 chmod 自身触发 inotify 死循环
        if [ "$(${pkgs.coreutils}/bin/stat -c '%a' /nix/store)" != "1771" ]; then
          ${pkgs.util-linux}/bin/mount -o remount,rw /nix/store
          ${pkgs.coreutils}/bin/chmod 1771 /nix/store
        fi
      '';
    };
  };
}
