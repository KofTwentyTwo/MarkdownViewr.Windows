################################################
# Copyright (c) 2026 James Maes (KofTwentyTwo) #
# SPDX-License-Identifier: MIT                 #
################################################

cmake_minimum_required(VERSION 3.25)
project(MarkdownViewr2 LANGUAGES CXX)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WIDGETS REQUIRED IMPORTED_TARGET Qt6Widgets=6.8.2 Qt6Concurrent=6.8.2)
enable_testing()

set(library "libMarkdownViewr2Native.so")
configure_file("${CMAKE_SOURCE_DIR}/../artifacts/native/${library}" "${CMAKE_BINARY_DIR}/${library}" COPYONLY)
foreach(target IN ITEMS MarkdownViewr2 test_shell)
   add_executable(${target} viewer.cpp)
   target_compile_features(${target} PRIVATE cxx_std_20)
   target_compile_options(${target} PRIVATE -Wall -Wextra -Werror)
   target_link_libraries(${target} PRIVATE PkgConfig::WIDGETS "${CMAKE_BINARY_DIR}/${library}")
   set_target_properties(${target} PROPERTIES BUILD_WITH_INSTALL_RPATH TRUE INSTALL_RPATH "$ORIGIN")
endforeach()

target_compile_definitions(test_shell PRIVATE MDV_TEST)
add_test(NAME reader COMMAND test_shell "${CMAKE_SOURCE_DIR}/../shared/Trip.md")
set_tests_properties(reader PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30)
