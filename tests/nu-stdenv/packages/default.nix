# Each package nuStdenv builds, put to work: a build that takes the package as an
# input, runs its program on a task or links a program with its library, and
# fails unless the result is right.  tests/nu-stdenv-packages-windows.sh builds them
# all.  The checks of tests/ladder/pkg-config.nix do the same from the bash
# stdenv for the libraries they name, which has a bash build take cmake, ninja,
# pkg-config and the libraries from nuStdenv.
let
  pkgs = import ../../.. { };
  inherit (pkgs) nuStdenv;

  # The program's or the library's check, nu code, with the commands of
  # check.nu.
  check =
    name: inputs: code:
    nuStdenv.mkDerivation {
      name = "check-${name}";
      nativeBuildInputs = inputs.tools or [ ];
      buildInputs = inputs.libraries or [ ];
      src = ./src;
      allowSubstitutes = false;
      dontConfigure = true;
      dontBuild = true;
      installPhase = ''
        source ${./check.nu}
        ${code}
        "ok" | save $env.out
      '';
    };

  # A compressor: what it makes of a file is smaller, and gives the file back.
  round-trip = name: package: pack: unpack: check name { tools = [ package ]; } ''
    let text = 1..5000 | each {|n| $"line ($n mod 97)\n" } | str join
    $text | save input
    ${pack}
    ${unpack}
    expect-true "is smaller" ((ls packed | get 0.size) < (ls input | get 0.size))
    expect "gives the file back" (open --raw output) $text
  '';

  # A program of ./src linked with what pkg-config says of a module.
  links = name: package: file: module: answer: check name { tools = [ pkgs.pkg-config ]; libraries = [ package ]; } ''
    link ${file} "${module}"
    expect "prints" (^./program.exe | str trim) "${answer}"
  '';
in
{
  hello = check "hello" { tools = [ pkgs.hello ]; } ''
    expect "greets" (^hello.exe | str trim) "Hello, world!"
    expect "takes a greeting" (^hello.exe --greeting=Moin | str trim) "Moin"
  '';
  sed = check "sed" { } ''
    let sed = r#'${pkgs.sed}/bin/sed.exe'#
    expect "substitutes" ("one two\n" | ^$sed "s/two/three/" | str trim) "one three"
    expect "is GNU sed 4.10" (^$sed --version | lines | first | str contains "4.10") true
  '';
  greeter = check "greeter" { tools = [ pkgs.greeter ]; } ''
    expect-true "greets" ((^greeter.exe) | str contains "Hello from libgreet")
  '';
  zdemo = check "zdemo" { tools = [ pkgs.zdemo ]; } ''
    expect-true "names zlib" ((^zdemo.exe) | str contains "1.3.2")
  '';
  greeter-cmake = check "greeter-cmake" { tools = [ pkgs.greeter-cmake ]; } ''
    expect-true "greets" ((^greeter-cmake.exe) | str contains "Hello")
  '';
  greeter-cmake-ninja = check "greeter-cmake-ninja" { tools = [ pkgs.greeter-cmake-ninja ]; } ''
    expect-true "greets" ((^greeter-cmake.exe) | str contains "Hello")
  '';
  cmake = check "cmake" { tools = [ pkgs.cmake ]; } ''
    expect-true "gives its version" ((^cmake --version) | str contains "4.5.0")
    expect "computes" (^cmake -P compute.cmake | complete | get stderr | str trim) "6 * 7 = 42"
  '';
  ninja = check "ninja" { tools = [ pkgs.ninja ]; } ''
    expect "gives its version" (^ninja --version | str trim) "1.13.2"
    ^ninja -f copy.ninja
    expect "runs a rule" (open --raw copied) (open --raw copy.ninja)
  '';
  pkg-config = check "pkg-config" { tools = [ pkgs.pkg-config ]; libraries = [ pkgs.zlib ]; } ''
    expect "finds zlib" (^pkg-config --modversion zlib | str trim) "1.3.2"
  '';

  lua = check "lua" { tools = [ pkgs.lua ]; } ''
    expect "computes" (^lua -e "print(2^10 // 1 | 0, _VERSION)" | str trim) "1024\tLua 5.5"
    "print('compiled')" | save hello.lua
    ^luac -o hello.luac hello.lua
    expect "runs what luac compiled" (^lua hello.luac | str trim) "compiled"
  '';
  perl = check "perl" { tools = [ pkgs.perl ]; } ''
    expect "computes" (^perl -e "print 6 * 7") "42"
    # Modules compiled to a DLL of their own.
    expect "hashes" (^perl "-MDigest::SHA=sha256_hex" -e "print substr(sha256_hex('abc'), 0, 8)") "ba7816bf"
    expect "loads others" (^perl -MPOSIX -MSocket -MStorable -MEncode -MThread::Queue "-MList::Util=sum" -e "print sum(1..4)") "10"
  '';
  # perl runs a command by the shell PERL5SHELL names.
  cmd-sh = check "cmd-sh" { tools = [ pkgs.cmd-sh pkgs.perl ]; } ''
    let shell = which cmd-sh.exe | get 0.path | str replace --all '\' '/'
    let runs = {|command: string| ^$shell /c $command | str replace --all "\r" "" | str trim }
    expect "joins commands" (do $runs "echo a&& echo b") "a\nb"
    expect "takes the other branch" (do $runs "type nosuchfile 2>NUL || echo none") "none"
    expect "redirects a group" (do $runs "(echo a& echo b) > out & type out") "a\nb"
    expect "pipes" (do $runs "echo one two| sed s/two/three/") "one three"
    expect "tests for a file" (do $runs "if exist copy.ninja echo there") "there"
    $env.PERL5SHELL = $"($shell) /x/d/c"
    expect "serves perl" (^perl -e "print `echo a | sed s/a/b/ 2>&1`" | str trim) "b"
    expect-true "refuses a batch file" ((do { ^$shell /c "x.bat" } | complete | get exit_code) != 0)
  '';
  sqlite = check "sqlite" { tools = [ pkgs.sqlite ]; } ''
    ^sqlite3 test.db "create table t (a); insert into t values (40), (2);"
    expect "adds" (^sqlite3 test.db "select sum(a) from t" | str trim) "42"
  '';
  openssl = check "openssl" { tools = [ pkgs.openssl ]; } ''
    "secret" | save input
    ^openssl enc -aes-256-gcm -help o+e>| ignore
    ^openssl enc -aes-256-cbc -pbkdf2 -pass pass:x -in input -out packed
    ^openssl enc -d -aes-256-cbc -pbkdf2 -pass pass:x -in packed -out output
    expect "gives the file back" (open --raw output) "secret"
    ^openssl req -x509 -newkey ed25519 -nodes -subj "/CN=test" -keyout key.pem -out cert.pem
    expect-true "makes a certificate" ((^openssl x509 -in cert.pem -noout -subject) | str contains "test")
  '';

  brotli = round-trip "brotli" pkgs.brotli
    "^brotli -o packed input" "^brotli -d -o output packed";
  lz4 = round-trip "lz4" pkgs.lz4
    "^lz4 -q input packed" "^lz4 -q -d packed output";
  xz = round-trip "xz" pkgs.xz
    "^xz -c input | save packed" "^xz -dc packed | save output";
  libdeflate = round-trip "libdeflate" pkgs.libdeflate
    "^libdeflate-gzip -c input | save packed" "mv packed packed.gz; ^libdeflate-gzip -d -k packed.gz; mv packed output; mv packed.gz packed";

  libdeflate-library = links "libdeflate-library" pkgs.libdeflate "deflate.c" "libdeflate" "libdeflate gives 1000 bytes back";
  lua-library = links "lua-library" pkgs.lua "lua.c" "lua" "lua computes 42";
  sqlite-library = links "sqlite-library" pkgs.sqlite "sqlite.c" "sqlite3" "sqlite finds one two";
  liblzma = links "liblzma" pkgs.xz "lzma.c" "liblzma" "liblzma gives 1000 bytes back";
  openssl-library = links "openssl-library" pkgs.openssl "openssl.c" "openssl" "openssl hashes abc to ba7816bf";
  freetype = links "freetype" pkgs.freetype "freetype.c" "freetype2" "FreeType 2.15.0 starts";
  fmt = links "fmt" pkgs.fmt "fmt.cpp" "fmt" "fmt writes   42";
  soxr = links "soxr" pkgs.soxr "soxr.c" "soxr" "soxr makes 240 samples of 480";
  sdl3 = check "sdl3" { tools = [ pkgs.pkg-config ]; libraries = [ pkgs.sdl3 pkgs.sdl3-mixer pkgs.sdl3-ttf ]; } ''
    link sdl3.c "sdl3-mixer sdl3-ttf"
    expect "prints" (^./program.exe | str trim) "SDL 3.4.22 starts, with sound and fonts"
  '';
  # gtest, lodepng and microsoft-gsl.
  cmake-libraries = check "cmake-libraries" { tools = [ pkgs.cmake ]; libraries = [ pkgs.gtest pkgs.lodepng pkgs.microsoft-gsl ]; } ''
    let make = $env.build.toolchain.make
    ^cmake -G "Unix Makefiles" $"-DCMAKE_MAKE_PROGRAM=($make)" $"-DCMAKE_AR=($env.AR)" -DCMAKE_CXX_COMPILER=g++ $"-DCMAKE_PREFIX_PATH=($env.build.libraries | str join ';')" -S cmake-libraries -B built
    ^cmake --build built
    expect-true "passes its test" ((^./built/libraries.exe) | str contains "PASSED")
  '';
  # The game's own tests play it, in its build.  Without the files of Dune II it is
  # only asked for its usage here.
  dunelegacy = check "dunelegacy" { tools = [ pkgs.dunelegacy ]; } ''
    let asked = ^dunelegacy.exe --usage | complete
    expect-true "gives its usage" ($asked.stderr + $asked.stdout | str contains "--PlayerName")
    expect-true "has its data" (r#'${pkgs.dunelegacy}/share/dunelegacy/LEGACY.PAK'# | path exists)
  '';
  zlib = links "zlib" pkgs.zlib "zlib.c" "zlib" "zlib gives 1000 bytes back";
  libpng = links "libpng" pkgs.libpng "png.c" "libpng" "libpng gives a 3x2 image back";
  cjson = links "cjson" pkgs.cjson "cjson.c" "libcjson" "cjson reads 42";
  pugixml = links "pugixml" pkgs.pugixml "pugixml.cpp" "pugixml" "pugixml reads 42";
  SDL2 = links "SDL2" pkgs.SDL2 "sdl.c" "sdl2" "SDL 2.32.10 starts";
  curl = check "curl" { tools = [ pkgs.pkg-config ]; libraries = [ pkgs.curl ]; } ''
    expect-true "has TLS, zlib and brotli" ((^curl.exe --version) =~ '(?s)Schannel.*zlib.*brotli')
    link curl.c libcurl
    let url = $"file:///($env.PWD | str replace --all '\' '/')/copy.ninja"
    expect "the library reads a file" (^./program.exe $url | str replace --all "\r" "" | str trim) (open --raw copy.ninja | str trim)
  '';
}
