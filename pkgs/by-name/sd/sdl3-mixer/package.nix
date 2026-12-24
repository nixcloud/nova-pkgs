# SDL3_mixer, which plays and mixes sounds, built with CMake as
# SDL3_mixer.dll.  It reads WAVE, AIFF, VOC, AU, MP3, FLAC, Ogg Vorbis and MIDI by
# the code in its own source.  What takes a library the set does not have is left
# out: Opus, WavPack, the module formats and those of game consoles.
{
  nuStdenv,
  fetchurl,
  cmake,
  sdl3,
}:
let
  version = "3.2.6";
in
nuStdenv.mkDerivation {
  pname = "sdl3-mixer";
  inherit version;

  src = fetchurl {
    url = "https://github.com/libsdl-org/SDL_mixer/releases/download/release-${version}/SDL3_mixer-${version}.tar.gz";
    sha256 = "21ae2d101350e0aae075383c01a51aa5a66f18bf87181fd83df1707926b50569";
  };

  nativeBuildInputs = [ cmake ];
  propagatedBuildInputs = [ sdl3 ];

  configurePhase.flags = [
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    # A format whose library is missing stops the build and is not left out.
    "-DSDLMIXER_STRICT=ON"
    "-DSDLMIXER_VENDORED=OFF"
    "-DSDLMIXER_DEPS_SHARED=OFF"
    "-DSDLMIXER_FLAC_LIBFLAC=OFF"
    "-DSDLMIXER_GME=OFF"
    "-DSDLMIXER_MIDI_FLUIDSYNTH=OFF"
    "-DSDLMIXER_MOD=OFF"
    "-DSDLMIXER_MP3_MPG123=OFF"
    "-DSDLMIXER_OPUS=OFF"
    "-DSDLMIXER_VORBIS_VORBISFILE=OFF"
    "-DSDLMIXER_WAVPACK=OFF"
    "-DSDLMIXER_TESTS=OFF"
    "-DSDLMIXER_EXAMPLES=OFF"
  ];

  meta = {
    homepage = "https://github.com/libsdl-org/SDL_mixer";
    description = "SDL sound mixing library";
  };
}
