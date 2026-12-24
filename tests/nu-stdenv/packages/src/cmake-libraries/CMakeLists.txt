# Libraries with a CMake package and no .pc file.
cmake_minimum_required(VERSION 3.16)
project(libraries LANGUAGES CXX)
find_package(GTest CONFIG REQUIRED)
find_package(lodepng CONFIG REQUIRED)
find_package(Microsoft.GSL CONFIG REQUIRED)
add_executable(libraries main.cpp)
target_link_libraries(libraries PRIVATE GTest::gtest_main lodepng Microsoft.GSL::GSL)
