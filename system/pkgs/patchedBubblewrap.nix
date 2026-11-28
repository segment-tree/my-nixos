{ bubblewrap }:

# O_PATH lets bubblewrap open mount destination parents in a mode 1771 /nix/store.
bubblewrap.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace bubblewrap.c \
      --replace-fail 'openat_in_root ("/newroot", "/", O_DIRECTORY)' \
                     'openat_in_root ("/newroot", "/", O_PATH | O_DIRECTORY)' \
      --replace-fail 'openat_in_root ("/newroot", fn, O_DIRECTORY)' \
                     'openat_in_root ("/newroot", fn, O_PATH | O_DIRECTORY)'
  '';
})
