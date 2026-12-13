{
  appimageTools,
  fetchurl,
  lib,
  libxkbcommon,
  makeWrapper,
  symlinkJoin,
  sources ? import ./sources.nix,
}:

let
  pname = "horizon-launcher";
  inherit (sources) version;

  src = fetchurl {
    inherit (sources) url hash;
    name = "${pname}-${version}.AppImage";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };

  app = appimageTools.wrapAppImage {
    inherit pname version;

    src = appimageContents;

    extraPkgs =
      pkgs: with pkgs; [
        alsa-lib
        dbus
        fontconfig
        freetype
        gamemode
        gcc
        glibc.dev
        libglvnd
        libx11
        libxcb
        libxcursor
        libxext
        libxi
        libxkbcommon
        libxrandr
        libxrender
        libxtst
        libxxf86vm
        pkg-config
        procps
        udev
        vulkan-loader
        wayland
        xdg-utils
        zlib
      ];

    extraInstallCommands = ''
      install -Dm444 ${appimageContents}/horizon-launcher.desktop $out/share/applications/${pname}.desktop
      substituteInPlace $out/share/applications/${pname}.desktop \
        --replace-fail 'Icon=horizon' 'Icon=${pname}'
      echo 'StartupNotify=true' >> $out/share/applications/${pname}.desktop
      install -Dm444 ${appimageContents}/horizon.png $out/share/icons/hicolor/512x512/apps/${pname}.png
      install -Dm444 ${appimageContents}/horizon.png $out/share/pixmaps/${pname}.png
    '';

    meta = with lib; {
      description = "Launcher for Horizon, Minecraft: Java Edition rewritten in Rust";
      longDescription = ''
        Horizon is a from-scratch Rust reimplementation of Minecraft: Java
        Edition. This package wraps the official Linux AppImage built by the
        Horizon team and pins it by URL and SHA-256 hash. The launcher
        downloads the game engine itself, so no Minecraft files are shipped.
      '';
      homepage = "https://playhorizon.dev";
      license = licenses.lgpl3Plus;
      platforms = [ "x86_64-linux" ];
      sourceProvenance = [ sourceTypes.binaryNativeCode ];
      mainProgram = pname;
    };
  };
in
symlinkJoin {
  name = "${pname}-${version}";

  paths = [ app ];

  nativeBuildInputs = [ makeWrapper ];

  postBuild = ''
    wrapProgram $out/bin/${pname} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libxkbcommon ]} \
      --set HORIZON_LAUNCHER_NO_SELF_UPDATE 1 \
      --set HORIZON_LAUNCHER_DESKTOP_EXEC ${pname}
  '';

  meta = app.meta;
}
