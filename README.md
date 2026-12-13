# horizon-flake

The [Horizon](https://github.com/horizon-rust/horizon) launcher — Minecraft:
Java Edition 26.3 rewritten in Rust — packaged from the official Linux AppImage.

- Source: `horizon-launcher-linux-x86_64.AppImage`, downloaded with `fetchurl`
  from the upstream `launcher@<version>` GitHub release and pinned by URL and
  SHA-256 in `sources.nix`. Every Horizon release has its own immutable tag, so
  a pinned URL never goes stale
- Binary: `horizon-launcher` (with `.desktop` launcher and the Horizon icon)
- Self-update is disabled with `HORIZON_LAUNCHER_NO_SELF_UPDATE=1`; update the
  flake instead so the package stays reproducible
- The launcher downloads the Horizon engine and needs your own copy of
  Minecraft: Java Edition, exactly like the upstream AppImage. No Minecraft
  files are shipped
- Platform: `x86_64-linux`

## Try it

```bash
nix run .
```

## Use in your NixOS flake

```nix
# flake.nix inputs
horizon-flake = {
  url = "github:Matko802/horizon-flake";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

```nix
# overlay
nixpkgs.overlays = [ inputs.horizon-flake.overlays.default ];
```

```nix
environment.systemPackages = with pkgs; [
  horizon-launcher
];
```

## Update

`sources.nix` is the only file that needs to change between releases.

```bash
GH_TOKEN=... nix run .#update              # re-pin the newest launcher release
GH_TOKEN=... nix run .#update -- --check  # exit 1 when sources.nix is stale
```

`GH_TOKEN` is only needed to avoid the low anonymous GitHub API rate limit.

Automatically: the `Update Horizon` GitHub Actions workflow runs every hour and
on manual dispatch. It asks the GitHub API for the newest non-prerelease
`launcher@` release, reads the published SHA-256 digest of the AppImage,
rewrites `sources.nix`, builds the package, and commits the change to `main`.
Consumers get the new version from `nix flake update horizon-flake`.

Note that scheduled workflows are disabled by GitHub after 60 days without
repository activity; re-enable them from the Actions tab if that happens.

## Troubleshooting

- `xkbcommon: ERROR: ... unrecognized keysym "dead_hamza" ...`: the AppImage
  bundles an older libxkbcommon than nixpkgs, and that copy cannot parse the
  Compose file shipped by the current libX11. The wrapper prepends nixpkgs'
  libxkbcommon to `LD_LIBRARY_PATH`, so these messages disappear.
- If the app does not appear in a running desktop shell's application menu,
  restart the shell or log out and back in. Quickshell (sharkshell) loads the
  desktop-entry list at startup and does not always notice newly installed
  entries.
