# Dune Legacy, an engine for Westwood's game Dune II, from the branch modernize of
# henricj's fork, which is built with CMake on SDL3.
#
# To play, the game needs the files of Dune II itself, which are not free and are
# not here: HARK.PAK, ATRE.PAK, ORDOS.PAK, ENGLISH.PAK, DUNE.PAK, SCENARIO.PAK,
# MENTAT.PAK, VOC.PAK, MERC.PAK, FINALE.PAK, INTRO.PAK, INTROVOC.PAK and SOUND.PAK.
# It looks for them in %APPDATA%\dunelegacy\data, beside its own files in
# share/dunelegacy.
#
# The check phase runs the project's tests.  Those of the simulation play whole
# games without a screen, on the data the project has of its own.
#
# The five libraries in external are git submodules, which an archive of GitHub's
# leaves out, so each is fetched at the commit the fork names.
{
  nuStdenv,
  fetchurl,
  cmake,
  fmt,
  gtest,
  lodepng,
  microsoft-gsl,
  sdl3,
  sdl3-mixer,
  sdl3-ttf,
  soxr,
  zlib,
}:
let
  version = "0.96.4-unstable-2026-07-31";

  fetchCommit =
    owner: repo: rev: sha256:
    fetchurl {
      url = "https://github.com/${owner}/${repo}/archive/${rev}.tar.gz";
      name = "${repo}-${rev}.tar.gz";
      inherit sha256;
    };

  submodules = {
    adplug = fetchCommit "henricj" "adplug" "e265c127c4addf6f9b5e06dca0765d93eea338a8" "d6c196e03f6e738be75098de3b16c1ff43b28cf3573976dc7afa8a99db6abd40";
    digestpp = fetchCommit "henricj" "digestpp" "9a1afa1459fa71ab544775f1b1c0a6298978d9fd" "2a44987b326fdc21ad01141ba11b997dd4ff008e543306357d4d3b1d092a9779";
    enet = fetchCommit "lsalzman" "enet" "1e80a78f481cb2d2e4d9a0e2718b91995f2de51c" "2a71d27b45cf00d87297a588d3f5fe801bc8bce8a5a113dea0ee03be1d9c25e6";
    libbinio = fetchCommit "henricj" "libbinio" "0247cc24d3d597bfc0c19381352bfd3bf0b0b6c8" "8b5f4d15e9a941f41a0a51a6aaedb80a6d785b92c6f0af3561e0373d2ae74ad0";
    rectpack2D = fetchCommit "TeamHypersomnia" "rectpack2D" "bbc9d0ec05b9b508f6c781667fec718bf9e78d21" "c7e8dc9939784cd6e8e599754186d12a67128df43e103cbac5cfc1d7dd2ef174";
  };

  package = nuStdenv.mkDerivation {
    pname = "dunelegacy";
    inherit version;

    src = fetchCommit "henricj" "dunelegacy" "4bb06ab68b57bf973dd024044d521203cd50929e" "133be3da14e94f006970d9547213f31c7b35c15229ac993bfcedddfe9301bdec";

    nativeBuildInputs = [ cmake ];
    buildInputs = [
      fmt
      lodepng
      microsoft-gsl
      sdl3
      sdl3-mixer
      sdl3-ttf
      soxr
      zlib
    ];

    postUnpack = builtins.concatStringsSep "\n" (
      builtins.attrValues (
        builtins.mapAttrs (
          name: archive: "^tar -xzf r#'${archive}'# -C external/${name}/${name} --strip-components=1"
        ) submodules
      )
    );
    # The fork is built for Windows with Visual C++.  For gcc, the patch
    #   - turns off link-time optimization, which needs gcc's plugin in ar;
    #   - links the engine's two libraries, each of which needs the other, as on Linux;
    #   - gives the version of Windows by numbers, as gcc's threads look at it before
    #     any header defines the names;
    #   - includes share.h where it is used.
    # It has the program look for its data in ../share/dunelegacy too.
    patches = [ ./mingw.patch ];
    # The build has this header from git, which an archive has not.
    postPatch = ''
      '#define DUNE_GITVERSION_DESCRIBE "${version}"' + "\n" | save include/dune_gitversion.h
    '';
    configurePhase.flags = [
      "-DVCPKG_TARGET_TRIPLET=x64-mingw-dynamic"
      # The check for ldexp declares it otherwise than gcc knows it, and fails.
      "-DWITH_MATH=1"
    ];
    preConfigure = ''
      # Everything is installed in the prefix itself.
      $configureFlags ++= [$"-DCMAKE_INSTALL_PREFIX=($env.out)/share/dunelegacy"]
    '';
    postInstall = ''
      mkdir ($env.out)/bin
      mv ($env.out)/share/dunelegacy/dunelegacy.exe ($env.out)/bin/
    '';

    doCheck = true;
    checkInputs = [ gtest ];

    meta = {
      homepage = "https://github.com/henricj/dunelegacy";
      description = "Engine for the real-time strategy game Dune II";
      mainProgram = "dunelegacy";
    };
  };
in
# The sources ci/sources.nix lists.
package // { srcs = package.srcs ++ builtins.attrValues submodules; }
