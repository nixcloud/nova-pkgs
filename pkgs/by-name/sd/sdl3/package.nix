# SDL3, the Simple DirectMedia Layer, built with CMake as SDL3.dll, which
# reaches the screen, the sound and the controllers through Windows' own DLLs.
#
# SDL3 has a program include SDL_main.h for a WinMain, so unlike SDL2 it has no
# library for one.  Its tests, which want a screen and sound, are not built.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  version = "3.4.22";
in
nuStdenv.mkDerivation {
  pname = "sdl3";
  inherit version;

  src = fetchurl {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-${version}/SDL3-${version}.tar.gz";
    sha256 = "60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427";
  };

  nativeBuildInputs = [ cmake ];

  # The Android projects hold symbolic links, which busybox's tar cannot make,
  # and a prebuilt gradle-wrapper.jar, and no build for Windows reads them.
  unpackPhase.exclude = [ "SDL3-${version}/android-project*" ];
  # sdl3.pc puts the prefix before each directory, which the phase gives as an
  # absolute path.
  configurePhase.flags = [
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DSDL_TESTS=OFF"
    "-DSDL_TEST_LIBRARY=OFF"
  ];

  meta = {
    homepage = "https://www.libsdl.org/";
    description = "Cross-platform development library";
  };
}
