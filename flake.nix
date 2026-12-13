{
  description = "Horizon launcher packaged from the official Linux AppImage";

  inputs.nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        horizon-launcher = pkgs.callPackage ./package.nix { };
        default = horizon-launcher;
      });

      apps = forAllSystems (pkgs: {
        update = {
          type = "app";
          program = "${pkgs.writeShellApplication {
            name = "horizon-update";
            runtimeInputs = with pkgs; [
              bash
              coreutils
              curl
              nix
              python3
            ];
            text = ''
              exec ${./scripts/update.sh} "$@"
            '';
          }}/bin/horizon-update";
        };
      });

      overlays.default = final: _prev: {
        horizon-launcher = final.callPackage ./package.nix { };
      };
    };
}
