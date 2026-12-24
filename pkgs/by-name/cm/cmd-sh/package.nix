# cmd-sh runs the part of cmd.exe's language that Perl's makefiles for Windows,
# and commands a perl script gives system, are written in (cmd-sh.c says which),
# so a build of them starts no cmd.exe, a program from outside the store.
#
#   make SHELL=.../cmd-sh.exe .SHELLFLAGS=/c      for such a makefile
#   PERL5SHELL=".../cmd-sh.exe /x/d/c"            for perl
{ nuStdenv }:
nuStdenv.mkDerivation {
  name = "cmd-sh";
  src = ./cmd-sh.c;
  dontUnpack = true;
  dontConfigure = true;
  buildPhase = ''
    ^gcc -O2 -Wall -Wextra -Werror -s $env.src -o cmd-sh.exe
  '';
  installPhase = ''
    mkdir ($env.out)/bin
    cp cmd-sh.exe ($env.out)/bin/cmd-sh.exe
  '';
  meta = {
    description = "Small shell for makefiles and commands written for cmd.exe";
    mainProgram = "cmd-sh";
  };
}
