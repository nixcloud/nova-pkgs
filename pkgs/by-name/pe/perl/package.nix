# Perl, built with its own makefile for Windows and gcc.
#
# That makefile, and those Perl's MakeMaker writes for the modules, are in the
# language of cmd.exe, a program from outside the store.  cmd-sh runs the part of
# it they use: make takes it as SHELL and perl as PERL5SHELL, so nothing here
# starts cmd.exe.  A perl script that gives system a command with a pipe or a
# redirection has perl start cmd.exe still, unless PERL5SHELL names another shell.
#
# perl.exe reads nothing from the registry (USE_NO_REGISTRY), which is the
# machine's and not the build's inputs'.
#
# $Config{libpth}, where MakeMaker looks for the libraries a module links,
# names the directories of the compiler, so perl keeps the compiler in the store.
{
  nuStdenv,
  fetchurl,
  cmd-sh,
}:
let
  version = "5.44.0";
in
nuStdenv.mkDerivation {
  pname = "perl";
  inherit version;

  src = fetchurl {
    url = "https://www.cpan.org/src/5.0/perl-${version}.tar.gz";
    sha256 = "3b855066b92491cb40e86affb1ca57d1a388aa43e51b91c7806a32c2f65f96c3";
  };

  # SHELL is cmd-sh's, given to make below, which the makefile's own would hide.
  # The compiler's version, printed and not used, is taken apart with a loop
  # cmd-sh does not know.
  postPatch = ''
    let makefile = open --raw win32/GNUmakefile | lines | where {|line| $line !~ '^(GCCVER[123]|SHELL)\s*:=' }
    $makefile | str join "\n" | $in + "\n" | save --force win32/GNUmakefile

    # MakeMaker names COMSPEC as the shell of the makefiles it writes.  Where that
    # is cmd-sh, make has to start it as cmd-sh takes it.
    substitute-in-place cpan/ExtUtils-MakeMaker/lib/ExtUtils/MM_Win32.pm {
      '"\nSHELL = $ENV{COMSPEC}\n";': '"\nSHELL = $ENV{COMSPEC}\n" . ($ENV{COMSPEC} =~ m{cmd-sh} ? ".SHELLFLAGS = /c\n" : "");'
    }
  '';

  configurePhase = ''
    let tools = $env.PWD | path join tools
    mkdir $tools
    cp $env.build.toolchain.make ($tools | path join gmake.exe)
    let shell = r#'${cmd-sh}/bin/cmd-sh.exe'# | str replace --all '\' '/'
    $env.PATH = [$tools] ++ $env.PATH
    $env.PERL5SHELL = $"($shell) /x/d/c"
    $env.COMSPEC = $shell    # the SHELL of the makefiles MakeMaker writes

    # The compiler's directory, under which the makefile looks for its libraries.
    let library = ^gcc -print-file-name=libws2_32.a | str trim | path expand
    let compiler = $library | path dirname --num-levels 3
    # The makefile names ar and dlltool: not busybox's ar, which PATH has.
    $env.PATH = [($env.AR | path dirname)] ++ $env.PATH

    let perlMake = [
      -C win32
      $"SHELL=($shell)"
      ".SHELLFLAGS=/c"
      $"INST_TOP=($env.out | str replace --all '/' '\')"
      $"CCHOME=($compiler)"
      "SKIP_CCHOME_CHECK=define"
      "USE_NO_REGISTRY=define"
      "EMAIL=nobody@example.invalid"
    ]
  '';
  buildPhase = ''
    ^gmake ...$perlMake $"-j($env.build.cores)"
  '';
  installPhase = ''
    ^gmake ...$perlMake installbare
  '';

  meta = {
    homepage = "https://www.perl.org/";
    description = "Standard implementation of the Perl 5 programming language";
    mainProgram = "perl";
  };
}
