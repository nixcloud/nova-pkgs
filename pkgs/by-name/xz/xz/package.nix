# XZ Utils: xz.exe and liblzma, as a DLL and a static library, by configure, make
# and make install, with the project's tests in the check phase.  xzgrep, xzdiff
# and the other shell scripts are left out, as in upstream's own build for
# Windows: each names /bin/sh.
{ nuStdenv, fetchurl }:
let
  version = "5.8.5";
in
nuStdenv.mkDerivation {
  pname = "xz";
  inherit version;

  src = fetchurl {
    url = "https://github.com/tukaani-project/xz/releases/download/v${version}/xz-${version}.tar.gz";
    sha256 = "7393bd41ebac79c9817547f27b599a55db5574978f5902453f5a9e6665fec789";
  };

  # libtool takes a MinGW build for one on MSYS, whose paths, /c/..., it has
  # cygpath or cmd respell.  The stdenv's bash spells a path C:/... already,
  # so nothing is to be converted, and the lt_cv flags are configure's answers.
  configurePhase.flags = [
    "--disable-scripts"
    "lt_cv_to_host_file_cmd=func_convert_file_noop"
    "lt_cv_to_tool_file_cmd=func_convert_file_noop"
    "lt_cv_cmd_slashes=one"
  ];

  # configure looks for a shell in /bin alone.
  preConfigure = ''
    $configureFlags ++= [$"gl_cv_posix_shell=($env.SHELL)"]
  '';

  # The scripts among the tests name /bin/sh, and programs without .exe.
  # The programs import liblzma, which Windows looks for on PATH.  libtool's
  # wrapper of each joins its own directories to PATH by a colon, which spoils the
  # first one there, so that is one nothing needs.
  doCheck = true;
  checkPhase.path = [
    "."
    "src/liblzma/.libs"
  ];
  preCheck = ''
    for script in ((glob tests/test_*.sh) ++ (glob tests/test_compress_generated_{abc,random,text})) {
      open --raw $script
      | str replace "#!/bin/sh" $"#!($env.SHELL)"
      | str replace --all --regex '(?m)^(XZ|XZDEC|DECODE_BYTE_BY_BYTE)=(\S+)$' '$1=$2.exe'
      | str replace --all "./create_compress_files " "./create_compress_files.exe "
      | save --force $script
    }
  '';

  meta = {
    homepage = "https://tukaani.org/xz/";
    description = "General-purpose data compression software, successor of LZMA";
    mainProgram = "xz";
  };
}
