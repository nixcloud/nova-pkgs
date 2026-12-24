cmake_minimum_required(VERSION 3.16)
project(lodepng LANGUAGES CXX)

include(CTest)

add_library(lodepng lodepng.cpp)
target_include_directories(lodepng PUBLIC
  $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>
  $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)

install(TARGETS lodepng EXPORT lodepng-config
  ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR})
install(FILES lodepng.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
install(EXPORT lodepng-config DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/lodepng)

if(BUILD_TESTING)
  add_executable(unittest lodepng_unittest.cpp lodepng_util.cpp)
  target_link_libraries(unittest lodepng)
  add_test(NAME unittest COMMAND unittest)
endif()
