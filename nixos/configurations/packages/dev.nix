# nixos/configurations/packages/dev.nix — Editor + dev tools

{ config, pkgs, lib, ... }:

{
  # ── Development Tools ─────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # Editor
    neovim

    # Dev / DB
    dbeaver-bin
    postman
    android-studio
    android-tools
    gnumake
    ripgrep
    heroku
    jdk21

    # Android CLI (agent-first CLI for Android development).
    # Versioned URL (not .../cli/latest/...) — `latest` is mutable and breaks
    # the fixed hash whenever Google ships a new build. Bump version+hash
    # together from https://developer.android.com/tools/agents/android-cli/release-notes.
    (stdenvNoCC.mkDerivation {
      pname = "android-cli";
      version = "1.1.17205650";
      src = fetchurl {
        url = "https://dl.google.com/android/cli/1.1.17205650/linux_x86_64/android";
        hash = "sha256-nx8W1w+3t2CSB1AWGlHSuR+Cr2STsEuMBsbK2TjXvT0=";
      };
      dontUnpack = true;
      installPhase = ''
        mkdir -p $out/bin
        cp $src $out/bin/android
        chmod +x $out/bin/android
      '';
    })
  ];
}
