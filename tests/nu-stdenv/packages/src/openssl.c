#include <openssl/evp.h>
#include <openssl/ssl.h>
#include <stdio.h>

int main(void) {
  unsigned char hash[EVP_MAX_MD_SIZE];
  unsigned int size;
  SSL_CTX *context = SSL_CTX_new(TLS_client_method());
  if (!context) return 1;
  SSL_CTX_free(context);
  if (!EVP_Digest("abc", 3, hash, &size, EVP_sha256(), NULL)) return 2;
  printf("openssl hashes abc to %02x%02x%02x%02x\n", hash[0], hash[1], hash[2], hash[3]);
  return 0;
}
