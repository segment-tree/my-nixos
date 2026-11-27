{ config, pkgs, lib, ... }:

{
  home.packages = with pkgs; [
    # create a fhs environment by command `fhs`, so we can run non-nixos packages in nixos!
    (let
      base = pkgs.appimageTools.defaultFhsEnvArgs;
      # Only this FHS launcher needs the workaround for /nix/store mode 1771.
      # O_PATH lets bwrap open mount destination parents without read permission.
      patchedBubblewrap = pkgs.bubblewrap.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace bubblewrap.c \
            --replace-fail 'openat_in_root ("/newroot", "/", O_DIRECTORY)' \
                           'openat_in_root ("/newroot", "/", O_PATH | O_DIRECTORY)' \
            --replace-fail 'openat_in_root ("/newroot", fn, O_DIRECTORY)' \
                           'openat_in_root ("/newroot", fn, O_PATH | O_DIRECTORY)'
        '';
      });
      buildFHSEnv = pkgs.buildFHSEnv.override {
        bubblewrap = patchedBubblewrap;
      };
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
