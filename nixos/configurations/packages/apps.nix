# nixos/configurations/packages/apps.nix — GUI apps + desktop environment

{ config, pkgs, lib, inputs, ... }:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  master = inputs.nixpkgs-master.legacyPackages.${system};
in
{
  # ── GUI Applications ──────────────────────────────────────
  environment.systemPackages = with pkgs; [
    ghostty
    claude-code
    nautilus
    ffmpegthumbnailer
    sushi
    bitwarden-desktop
    brave
    (discord.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        gappsWrapperArgs+=("--add-flags" "--enable-features=WebRTCPipeWireCapturer")
      '';
    }))
    obsidian
    spotify

    # Zen Browser (flake input)
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default

    # ── Media / Gaming ──────────────────────────────────────
    vlc
    steam
    cemu
    master.godot_4_8 # Godot 4.8 game engine (nixpkgs-master; pinado 26.11 ainda tem 4.7.2)
    mangohud         # GPU/CPU overlay for games & emulators (toggle: Shift_R+F9)
    gimp
    qbittorrent
    qalculate-gtk
    pavucontrol
    gparted

    # ── Desktop environment ─────────────────────────────────
    # quickshell, launcher (spotlight) and notifications are provided
    # by DankMaterialShell (home-manager module in home.nix)
    awww
    networkmanagerapplet
    networkmanager_dmenu
    hyprpolkitagent

    # ── Icons ───────────────────────────────────────────────
    catppuccin-papirus-folders

    # ── Image viewer ────────────────────────────────────────
    imv
  ];
}
