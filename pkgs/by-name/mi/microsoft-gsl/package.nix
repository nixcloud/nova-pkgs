# Microsoft's GSL, the types the C++ Core Guidelines name, which are headers
# alone.  nixpkgs calls it microsoft-gsl too: its gsl is GNU's scientific library.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  version = "5.0.1";
in
nuStdenv.mkDerivation {
  pname = "microsoft-gsl";
  inherit version;

  src = fetchurl {
    url = "https://github.com/microsoft/GSL/archive/refs/tags/v${version}.tar.gz";
    name = "microsoft-gsl-${version}.tar.gz";
    sha256 = "733a87a7eea56db075ee060735ba7616a27c1c55955f264d5473bf9e83294ad0";
  };

  nativeBuildInputs = [ cmake ];
  configurePhase.flags = [
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DGSL_TEST=OFF"
  ];

  meta = {
    homepage = "https://github.com/microsoft/GSL";
    description = "C++ Core Guidelines support library";
  };
}
