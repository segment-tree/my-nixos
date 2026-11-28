{ config, osConfig, pkgs, lib, ... }:

{
  home.packages = with pkgs; [
    # create a fhs environment by command `fhs`, so we can run non-nixos packages in nixos!
    (let
      base = pkgs.appimageTools.defaultFhsEnvArgs;
      patchedBubblewrap = pkgs.callPackage ../../../system/pkgs/patchedBubblewrap.nix { };
      buildFHSEnv = if osConfig.mine.machine.store1771 then pkgs.buildFHSEnv.override {
        bubblewrap = patchedBubblewrap;
      } else pkgs.buildFHSEnv;
    in
      buildFHSEnv (base // {
      name = "fhs";
      targetPkgs = pkgs: (
        # pkgs.buildFHSUserEnv 只提供一个最小 FHS 环境，缺少很多常用软件所必须的基础包
        # 所以直接使用它很可能会报错
        # pkgs.appimageTools 提供了大多数程序常用的基础包，所以我们可以直接用它来补充
        (base.targetPkgs pkgs) ++ ( with pkgs; [
          pkg-config
          ncurses
          webkitgtk_6_0
          libpng
          #fuse
          # 如果你的 FHS 程序还有其他依赖，把它们添加在这里
        ])
      );
      profile = "export FHS=1";
      runScript = "bash";
      extraOutputsToInstall = ["dev"];
    }))
  ];

  # ......
}
