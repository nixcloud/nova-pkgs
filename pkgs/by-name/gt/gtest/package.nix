# GoogleTest and GoogleMock, for tests in C++, built with CMake as static
# libraries.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  version = "1.18.0";
in
nuStdenv.mkDerivation {
  pname = "gtest";
  inherit version;

  src = fetchurl {
    url = "https://github.com/google/googletest/releases/download/v${version}/googletest-${version}.tar.gz";
    sha256 = "6e3191c1455468b3fc35a417fb565c1c5071aee1b7e7f85e30cf48a98d37d8b5";
  };

  nativeBuildInputs = [ cmake ];
  configurePhase.flags = [
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
  ];

  meta = {
    homepage = "https://github.com/google/googletest";
    description = "Google's framework for writing C++ tests";
  };
}
