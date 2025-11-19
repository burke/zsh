{
  pkgs ? import <nixpkgs> { },
}:
let
  lib = pkgs.lib;
  # Filter the local checkout; exclude VCS artifacts like .git sockets
  srcClean = lib.cleanSourceWith {
    src = ./.;
    filter = lib.cleanSourceFilter;
  };
in
pkgs.zsh.overrideAttrs (old: rec {
  version = "local-src";
  src = srcClean;

  # Apply local patch on top of nixpkgs’ patches
  patches = (old.patches or []) ++ [ ./0001-world.patch ];

  # Ensure manpages can be generated from .yo sources on all platforms.
  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.yodl ];

  # Keep outputs and flags from nixpkgs zsh (includes man/doc/info/html).
  outputs =
    old.outputs or [
      "out"
      "doc"
      "info"
      "man"
    ];

  # nixpkgs' postInstall references ${version} and removes zsh-${version};
  # with a git build the binary symlink may be named differently. Make this robust.
  postInstall = ''
        make install.info install.html
        mkdir -p $out/etc/
        cat > $out/etc/zshenv <<'EOF'
    if test -e /etc/NIXOS; then
      if test -r /etc/zshenv; then
        . /etc/zshenv
      else
        emulate bash
        alias shopt=false
        if [ -z "$__NIXOS_SET_ENVIRONMENT_DONE" ]; then
          . /etc/set-environment
        fi
        unalias shopt
        emulate zsh
      fi
      if test -r /etc/zshenv.local; then
        . /etc/zshenv.local
      fi
    else
      if test -r /etc/zshenv; then
        . /etc/zshenv
      fi
    fi
    EOF
        ${lib.optionalString (pkgs.stdenv.hostPlatform == pkgs.stdenv.buildPlatform) ''
          $out/bin/zsh -c "zcompile $out/etc/zshenv"
        ''}
        ${lib.optionalString (pkgs.stdenv.hostPlatform != pkgs.stdenv.buildPlatform) ''
          ${lib.getBin pkgs.buildPackages.zsh}/bin/zsh -c "zcompile $out/etc/zshenv"
        ''}
        mv $out/etc/zshenv $out/etc/zshenv_zwc_is_used || true

        # Be forgiving about the extra versioned binary name
        rm -f $out/bin/zsh-*

        mkdir -p $out/share/doc/
        if [ -d $out/share/zsh/htmldoc ]; then
          mv $out/share/zsh/htmldoc $out/share/doc/zsh-${version}
        fi
  '';
})
