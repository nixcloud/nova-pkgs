# FreeType, which reads and draws fonts, built with CMake as libfreetype.dll.
# It has no HarfBuzz, which is not in the set, and no bzip2, which only fonts of the
# X window system use.
#
# freetype2.pc requires zlib, libpng and brotli for itself alone, and pkg-config looks
# for what a file requires even so, so a package that takes freetype takes them.
{
  nuStdenv,
  fetchurl,
  cmake,
  pkg-config,
  brotli,
  libpng,
  zlib,
}:
let
  version = "2.15.0";
in
nuStdenv.mkDerivation {
  pname = "freetype";
  inherit version;

  src = fetchurl {
    urls = [
      "https://download.savannah.gnu.org/releases/freetype/freetype-${version}.tar.xz"
      "https://download.sourceforge.net/freetype/freetype-${version}.tar.xz"
    ];
    sha256 = "93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
  ];
  propagatedBuildInputs = [
    brotli
    libpng
    zlib
  ];

  configurePhase.flags = [
    # freetype2.pc puts its prefix before each.
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DBUILD_SHARED_LIBS=ON"
    "-DFT_REQUIRE_ZLIB=ON"
    "-DFT_REQUIRE_PNG=ON"
    "-DFT_REQUIRE_BROTLI=ON"
    "-DFT_DISABLE_HARFBUZZ=ON"
    "-DFT_DISABLE_BZIP2=ON"
  ];

  meta = {
    homepage = "https://freetype.org/";
    description = "Font rendering engine";
  };
}
