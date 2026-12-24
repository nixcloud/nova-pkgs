#include <gsl/gsl>
#include <gtest/gtest.h>
#include <lodepng.h>
#include <vector>

TEST(libraries, lodepng_gives_an_image_back) {
  const std::vector<unsigned char> image(2 * 2 * 4, 7);
  std::vector<unsigned char> png, read;
  unsigned width = 0, height = 0;
  ASSERT_EQ(lodepng::encode(png, image, 2, 2), 0u);
  ASSERT_EQ(lodepng::decode(read, width, height, png), 0u);
  EXPECT_EQ(width * height, 4u);
  EXPECT_EQ(gsl::span<const unsigned char>(read).size(), image.size());
  EXPECT_EQ(read, image);
}
