# The SoX Resampler library, which changes the sample rate of sound, built with
# CMake as libsoxr.dll.  The check phase runs the project's tests, with the build's DLL
# on PATH.
{
  nuStdenv,
  fetchurl,
  cmake,
}:
let
  version = "0.1.3";
in
nuStdenv.mkDerivation {
  pname = "soxr";
  inherit version;

  src = fetchurl {
    url = "https://download.sourceforge.net/soxr/soxr-${version}-Source.tar.xz";
    sha256 = "b111c15fdc8c029989330ff559184198c161100a59312f5dc19ddeb9b5a15889";
  };

  # One of its scripts is a symbolic link, which busybox's tar cannot make.
  unpackPhase.exclude = [ "soxr-${version}-Source/inst-check-soxr-lsr" ];

  # It writes its .pc files on every system but Windows.
  postPatch = ''
    substitute-in-place src/CMakeLists.txt {
      "elseif (NOT WIN32)": "else ()"
    }
  '';

  nativeBuildInputs = [ cmake ];
  configurePhase.flags = [
    # It asks for CMake 3.1, and CMake 4 refuses a project that asks for one
    # before 3.5.
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DWITH_OPENMP=OFF"
  ];
  doCheck = true;
  checkPhase.path = [ "src" ];

  meta = {
    homepage = "https://soxr.sourceforge.net/";
    description = "Audio resampling library";
  };
}
