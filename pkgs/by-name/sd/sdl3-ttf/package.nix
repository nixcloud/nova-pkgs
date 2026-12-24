# SDL3_ttf, which draws text with FreeType, built with CMake as SDL3_ttf.dll.
# It has no HarfBuzz, which joins the letters of scripts such as Arabic, and no
# PlutoSVG, which draws color emoji: neither is in the set.
{
  nuStdenv,
  fetchurl,
  cmake,
  freetype,
  sdl3,
}:
let
  version = "3.2.2";
in
nuStdenv.mkDerivation {
  pname = "sdl3-ttf";
  inherit version;

  src = fetchurl {
    url = "https://github.com/libsdl-org/SDL_ttf/releases/download/release-${version}/SDL3_ttf-${version}.tar.gz";
    sha256 = "63547d58d0185c833213885b635a2c0548201cc8f301e6587c0be1a67e1e045d";
  };

  nativeBuildInputs = [ cmake ];
  propagatedBuildInputs = [
    freetype
    sdl3
  ];

  configurePhase.flags = [
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DSDLTTF_STRICT=ON"
    "-DSDLTTF_VENDORED=OFF"
    "-DSDLTTF_HARFBUZZ=OFF"
    "-DSDLTTF_PLUTOSVG=OFF"
    "-DSDLTTF_SAMPLES=OFF"
  ];

  meta = {
    homepage = "https://github.com/libsdl-org/SDL_ttf";
    description = "SDL TrueType library";
  };
}
