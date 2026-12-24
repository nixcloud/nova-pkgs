# SQLite, from the amalgamation its authors generate: sqlite3.exe and the
# library, as a DLL with its import library and as a static one.
#
# configure is Tcl, run by the small Tcl interpreter the archive holds, which it
# compiles first.  The archive has no tests: those need a full Tcl.
{ nuStdenv, fetchurl }:
let
  version = "3.55.0";
in
nuStdenv.mkDerivation {
  pname = "sqlite";
  inherit version;

  src = fetchurl {
    url = "https://sqlite.org/2026/sqlite-autoconf-3550000.tar.gz";
    sha256 = "1d9c4569215c99f8e8e1c4a8aa405a89105de45bb1ce010a6bfba9dfa74049e8";
  };

  # The script that finds or compiles the Tcl interpreter is started by its first
  # line, which names /bin/sh, and gives the interpreter's name on a line with a
  # Windows line end.
  postPatch = ''
    substitute-in-place configure { '"$dir/autosetup-find-tclsh"': '"$SHELL" "$dir/autosetup-find-tclsh" | tr -d "\\r"' }
  '';

  # nixpkgs' options.
  configurePhase.flags = [
    "--disable-readline"
    "CFLAGS=${
      builtins.concatStringsSep " " (
        [ "-O2" ]
        ++ map (option: "-DSQLITE_${option}") [
          "ENABLE_COLUMN_METADATA"
          "ENABLE_DBSTAT_VTAB"
          "ENABLE_FTS3"
          "ENABLE_FTS3_PARENTHESIS"
          "ENABLE_FTS3_TOKENIZER"
          "ENABLE_FTS4"
          "ENABLE_FTS5"
          "ENABLE_GEOPOLY"
          "ENABLE_MATH_FUNCTIONS"
          "ENABLE_PREUPDATE_HOOK"
          "ENABLE_RBU"
          "ENABLE_RTREE"
          "ENABLE_SESSION"
          "ENABLE_STMT_SCANSTATUS"
          "ENABLE_UNLOCK_NOTIFY"
          "SOUNDEX"
          "SECURE_DELETE"
          "MAX_VARIABLE_NUMBER=250000"
          "MAX_EXPR_DEPTH=10000"
        ]
      )
    }"
  ];

  meta = {
    homepage = "https://sqlite.org/";
    description = "Self-contained, serverless, zero-configuration, transactional SQL database engine";
    mainProgram = "sqlite3";
  };
}
