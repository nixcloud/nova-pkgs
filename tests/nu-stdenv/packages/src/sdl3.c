#include <SDL3/SDL.h>
#include <SDL3_mixer/SDL_mixer.h>
#include <SDL3_ttf/SDL_ttf.h>
#include <stdio.h>

int main(void) {
  int version = SDL_GetVersion();
  if (!SDL_Init(SDL_INIT_EVENTS) || !TTF_Init() || !MIX_Init()) return 1;
  printf("SDL %d.%d.%d starts, with %s\n", SDL_VERSIONNUM_MAJOR(version), SDL_VERSIONNUM_MINOR(version),
         SDL_VERSIONNUM_MICRO(version), MIX_GetNumAudioDecoders() > 0 ? "sound and fonts" : "no sound");
  MIX_Quit();
  TTF_Quit();
  SDL_Quit();
  return 0;
}
