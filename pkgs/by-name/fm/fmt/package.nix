# {fmt}, a formatting library for C++, built with CMake as the static library
# libfmt.a.  The check phase runs the project's tests.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  version = "12.2.1";
in
nuStdenv.mkDerivation {
  pname = "fmt";
  inherit version;

  src = fetchurl {
    url = "https://github.com/fmtlib/fmt/archive/refs/tags/${version}.tar.gz";
    name = "fmt-${version}.tar.gz";
    sha256 = "449374d74f31b67796dece454d59b93e6f1538efcce0e9ac78000c98142c139e";
  };

  nativeBuildInputs = [ cmake ];
  configurePhase.flags = [
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DFMT_DOC=OFF"
  ];
  doCheck = true;

  meta = {
    homepage = "https://fmt.dev/";
    description = "Small, safe and fast formatting library";
  };
}
