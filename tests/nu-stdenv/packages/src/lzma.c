#include <lzma.h>
#include <stdio.h>
#include <string.h>

int main(void) {
  uint8_t in[1000], packed[2000], out[1000];
  size_t packedSize = 0, read = 0, written = 0;
  uint64_t memory = UINT64_MAX;
  memset(in, 'x', sizeof in);
  if (lzma_easy_buffer_encode(6, LZMA_CHECK_CRC64, NULL, in, sizeof in, packed, &packedSize, sizeof packed) != LZMA_OK) return 1;
  if (packedSize >= sizeof in) return 2;
  if (lzma_stream_buffer_decode(&memory, 0, NULL, packed, &read, packedSize, out, &written, sizeof out) != LZMA_OK) return 3;
  if (written != sizeof in || memcmp(in, out, sizeof in)) return 4;
  printf("liblzma gives %d bytes back\n", (int)written);
  return 0;
}
