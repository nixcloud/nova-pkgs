# OpenSSL 3.5, the long-term support series: openssl.exe, and libcrypto and
# libssl as DLLs with import libraries and as static ones, for its target mingw64.
#
# Its configure script and much of its build are Perl.  That target is for a perl
# of MSYS2, which writes paths with forward slashes; UnixPaths.pm has the
# set's perl, a program of Windows, write them so.  perl starts a command that
# needs a shell by cmd-sh, and not by cmd.exe, a program from outside the store.
#
# The certificates OpenSSL trusts by default are those in $out/etc/ssl, which
# has none, so a program names them, by SSL_CERT_FILE or itself.
{
  nuStdenv,
  fetchurl,
  perl,
  cmd-sh,
}:
let
  version = "3.5.10";
in
nuStdenv.mkDerivation {
  pname = "openssl";
  inherit version;

  src = fetchurl {
    url = "https://github.com/openssl/openssl/releases/download/openssl-${version}/openssl-${version}.tar.gz";
    sha256 = "809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03";
  };

  nativeBuildInputs = [
    perl
    cmd-sh
  ];

  # The scripts that write the assembly ask the compiler and the assembler for their
  # versions, with /dev/null for the input and the output, and leave out the code
  # for AVX and later where they get no answer.  gcc refuses one name for both.
  postPatch = ''
    for script in (glob crypto/**/*.pl) {
      let text = open --raw $script
      if ($text | str contains "/dev/null") {
        $text | str replace --all "-o /dev/null" "-o nul" | str replace --all "/dev/null" "NUL" | save --force $script
      }
    }
  '';

  configurePhase = ''
    $env.PERL5SHELL = $"(which cmd-sh.exe | get 0.path | str replace --all '\' '/') /x/d/c"
    $env.PERL5OPT = $"-I(r#'${./perl}'# | str replace --all '\' '/') -MUnixPaths"
    # The perl the makefile names, for the stdenv's bash.
    $env.PERL = which perl.exe | get 0.path | str replace --all '\' '/'
    $env.RC = $env.WINDRES
    run-posix $env.PERL ./Configure ...[
      mingw64
      shared
      $"--prefix=($env.out)"
      --libdir=lib
      $"--openssldir=($env.out)/etc/ssl"
    ]
  '';

  doCheck = true;
  checkPhase.target = "test";
  preCheck = ''
    $checkFlags ++= [$"HARNESS_JOBS=($env.build.cores)"]
  '';

  installPhase.targets = [
    "install_sw"
    "install_ssldirs"
  ];

  meta = {
    homepage = "https://www.openssl.org/";
    description = "Cryptographic library that implements the SSL and TLS protocols";
    mainProgram = "openssl";
  };
}
