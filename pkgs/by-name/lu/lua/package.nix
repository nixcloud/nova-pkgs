# Lua, built with its own makefile: the interpreter, the compiler luac, and the
# library as lua55.dll with an import library, liblua.dll.a, and as the static
# liblua.a.
#
# src/Makefile's target mingw runs make twice, with strip named by a name that is
# not on PATH and with no import library, so the build phase makes its two calls
# here with those given.
#
# Lua ships no .pc file, so lua.pc is written here, as nixpkgs does.
#
# The check phase runs the project's own tests, an archive of their own, in the
# portable mode their documentation names, which leaves out what needs a shell
# or a lot of memory.
{ nuStdenv, fetchurl }:
let
  version = "5.5.1";
  series = "5.5";

  tests = fetchurl {
    url = "https://www.lua.org/tests/lua-${version}-tests.tar.gz";
    sha256 = "da07b543872dc0bb2ff12aabd0c248578d78df3eb6b67efdc537a46d455c7f31";
  };

  package = nuStdenv.mkDerivation {
    pname = "lua";
    inherit version;

    src = fetchurl {
      url = "https://www.lua.org/ftp/lua-${version}.tar.gz";
      sha256 = "1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce";
    };

    dontConfigure = true;

    buildPhase = ''
      let make = [-C src $"-j($env.build.cores)" $"SHELL=($env.SHELL)"]
      run-posix make ...$make ...[
        LUA_A=lua55.dll
        LUA_T=lua.exe
        "AR=gcc -shared -Wl,--out-implib,liblua.dll.a -o"
        $"RANLIB=($env.STRIP) --strip-unneeded"
        SYSCFLAGS=-DLUA_BUILD_AS_DLL
        SYSLDFLAGS=-s
        lua.exe
      ]
      run-posix make ...$make ...[
        LUAC_T=luac.exe
        $"AR=($env.AR) rcu"
        $"RANLIB=($env.RANLIB)"
        SYSLDFLAGS=-s
        luac.exe
      ]
    '';

    doCheck = true;
    checkPhase = ''
      ^tar -xzf ${tests}
      let lua = $env.PWD | path join src lua.exe
      do { cd lua-${version}-tests; ^$lua -e "_U=true" all.lua }
    '';

    installPhase.flags = [
      "INSTALL_TOP=$(out)"
      "INSTALL_MAN=$(out)/share/man/man1"
      "TO_BIN=lua.exe luac.exe lua55.dll"
      "TO_LIB=liblua.a liblua.dll.a"
    ];
    postInstall = ''
      mkdir ($env.out)/lib/pkgconfig
      [
        $"prefix=($env.out)"
        "libdir=''${prefix}/lib"
        "includedir=''${prefix}/include"
        ""
        "Name: Lua"
        "Description: An Extensible Extension Language"
        "Version: ${version}"
        "Libs: -L''${libdir} -llua"
        "Cflags: -I''${includedir}"
      ] | str join "\n" | $in + "\n" | save ($env.out)/lib/pkgconfig/lua.pc
    '';

    passthru.luaversion = series;

    meta = {
      homepage = "https://www.lua.org/";
      description = "Powerful, fast, lightweight, embeddable scripting language";
      mainProgram = "lua";
    };
  };
in
# The sources ci/sources.nix lists.
package // { srcs = package.srcs ++ [ tests ]; }
