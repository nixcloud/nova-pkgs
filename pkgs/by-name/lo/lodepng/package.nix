# LodePNG, a PNG encoder and decoder in one C++ file, as the static library
# liblodepng.a.  It has no releases, so the version is the date of the commit.
#
# Upstream has no install and no CMake package.  CMakeLists.txt, which is this
# set's, gives it both, with the names of vcpkg's port: find_package(lodepng) and
# the target lodepng.  The check phase runs upstream's tests.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  rev = "95678a980e3f3d5633fa4a58a8d3e7b3854d64ee";
in
nuStdenv.mkDerivation {
  pname = "lodepng";
  version = "0-unstable-2026-12-07";

  src = fetchurl {
    url = "https://github.com/lvandeve/lodepng/archive/${rev}.tar.gz";
    name = "lodepng-${rev}.tar.gz";
    sha256 = "3a02f2598876d9e668f3db08dd053eb7f98a1811d72fb9aac39537079d423d33";
  };

  nativeBuildInputs = [ cmake ];
  postPatch = ''
    cp ${./CMakeLists.txt} CMakeLists.txt
  '';
  configurePhase.flags = [
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
  ];
  doCheck = true;

  meta = {
    homepage = "https://lodev.org/lodepng/";
    description = "PNG encoder and decoder in C and C++";
  };
}
