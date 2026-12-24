#include <ft2build.h>
#include FT_FREETYPE_H
#include <stdio.h>

int main(void) {
  FT_Library library;
  FT_Int major, minor, patch;
  if (FT_Init_FreeType(&library)) return 1;
  FT_Library_Version(library, &major, &minor, &patch);
  printf("FreeType %d.%d.%d starts\n", major, minor, patch);
  return FT_Done_FreeType(library);
}
