#include <soxr.h>
#include <stdio.h>

int main(void) {
  float in[480] = {0}, out[480];
  size_t made = 0;
  if (soxr_oneshot(48000, 24000, 1, in, 480, NULL, out, 480, &made, NULL, NULL, NULL)) return 1;
  printf("soxr makes %d samples of 480\n", (int)made);
  return 0;
}
