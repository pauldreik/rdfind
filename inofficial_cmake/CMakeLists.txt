cmake_minimum_required(VERSION 3.25)

file(READ ../VERSION.txt RDFIND_VERSION)
string(STRIP "${RDFIND_VERSION}" RDFIND_VERSION)

string(REGEX REPLACE "\\.next$" ".999" PROJECT_VERSION ${RDFIND_VERSION})
project(rdfind VERSION "${PROJECT_VERSION}")

find_package(PkgConfig)
pkg_check_modules(nettle REQUIRED nettle)

pkg_check_modules(xxhash IMPORTED_TARGET libxxhash)

if(xxhash_FOUND)
  set(HAVE_LIBXXHASH 1)
else()
  set(HAVE_LIBXXHASH 0)
endif()

configure_file(config.h.in config.h @ONLY)

# the implementation is in this object library, to make it possible to unit test
add_library(
  rdfindimpl OBJECT
  ../Checksum.cc
  ../Checksum.hh
  ../ChecksumTypes.hh
  ../CmdlineParser.cc
  ../CmdlineParser.hh
  ../Dirlist.cc
  ../Dirlist.hh
  ../EasyRandom.cc
  ../EasyRandom.hh
  ../Fileinfo.cc
  ../Fileinfo.hh
  ../Options.cc
  ../Options.hh
  ../RdfindDebug.hh
  ../Rdutil.cc
  ../Rdutil.hh
  ../UndoableUnlink.cc
  ../UndoableUnlink.hh)
target_include_directories(rdfindimpl PUBLIC "${CMAKE_CURRENT_BINARY_DIR}")
target_include_directories(rdfindimpl PUBLIC ..)
target_compile_features(rdfindimpl PUBLIC cxx_std_17)
if(CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
  target_compile_options(
    rdfindimpl
    PUBLIC -Wall
           -Wextra
           -Wpedantic
           -Wcast-align
           -Wcast-align=strict
           -Wcast-qual
           -Wconversion
           -Wdate-time
           -Wdouble-promotion
           -Wduplicated-branches
           -Wduplicated-cond
           -Wextra-semi
           -Wformat=2
           -Wlogical-op
           -Wmisleading-indentation
           -Wnon-virtual-dtor
           -Wnull-dereference
           -Wold-style-cast
           -Woverloaded-virtual
           -Wparentheses
           -Wshadow
           -Wsign-conversion
           -Wsuggest-attribute=const
           -Wsuggest-attribute=pure
           -Wsuggest-final-methods
           -Wsuggest-final-types
           -Wsuggest-override
           -Wunused
           -Wuseless-cast
           -Wzero-as-null-pointer-constant)
elseif(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  target_compile_options(
    rdfindimpl
    PUBLIC -Wall
           -Wextra
           -Wpedantic
           -Wcast-align
           -Wcast-qual
           -Wconversion
           -Wdate-time
           -Wdouble-promotion
           -Wextra-semi
           -Wformat=2
           -Wmisleading-indentation
           -Wnon-virtual-dtor
           -Wnull-dereference
           -Wold-style-cast
           -Woverloaded-virtual
           -Wparentheses
           -Wshadow
           -Wsign-conversion
           -Wsuggest-override
           -Wunused
           -Wzero-as-null-pointer-constant)
else()

endif()
target_link_libraries(rdfindimpl nettle)
if(xxhash_FOUND)
  target_link_libraries(rdfindimpl PkgConfig::xxhash)
endif()

# the executable mostly contains the main function
add_executable(rdfind ../rdfind.cc)
target_include_directories(rdfind PRIVATE ..)
target_link_libraries(rdfind PUBLIC rdfindimpl)

file(
  GENERATE
  OUTPUT .gitignore
  CONTENT "*")

# apt install libcatch2-dev
find_package(Catch2 3.7)

enable_testing()

find_program(SHELL_PROGRAM sh REQUIRED)
# this list is made with: ls testcases/*sh |sort |grep -v -E
# "(common_funcs|_speedtest)\.sh$"
set(testscripts
    testcases/checksum_buffersize.sh
    testcases/checksum_options.sh
    testcases/hardlink_fails.sh
    testcases/largefilesupport.sh
    testcases/md5collisions.sh
    testcases/sha1collisions.sh
    testcases/symlinking_action.sh
    testcases/unreadable_files.sh
    testcases/verify_deterministic_operation.sh
    testcases/verify_dryrun_option.sh
    testcases/verify_filesize_option.sh
    testcases/verify_maxfilesize_option.sh
    testcases/verify_nochecksum.sh
    testcases/verify_ranking.sh
    testcases/verify_size_savings.sh
    testcases/verify_skipfirstbytes.sh)

foreach(testscript ${testscripts})
  cmake_path(GET testscript STEM testname)
  add_test(
    NAME ${testname}
    COMMAND ${SHELL_PROGRAM} ${testscript}
    WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/..)
  set_tests_properties(${testname} PROPERTIES DEPENDS rdfind)
  set_tests_properties(${testname} PROPERTIES ENVIRONMENT
                                              RDFIND=$<TARGET_FILE:rdfind>)
endforeach()

if(Catch2_FOUND)
  # if Catch2 is built with a different standard library, we will get link
  # errors. therefore, check that it actually works before adding unit tests.
  # this makes it possible to build with libc++ when Catch2 is built with
  # libstdc++
  try_compile(
    catch2_works SOURCES
    ${CMAKE_CURRENT_SOURCE_DIR}/../unittests/test_compile.cc
    LINK_LIBRARIES Catch2::Catch2WithMain)

  if(catch2_works)
    set(unittests test_checksum test_options)
    foreach(unittest ${unittests})
      add_executable(${unittest} ../unittests/${unittest}.cc)
      target_compile_features(${unittest} PRIVATE cxx_std_20)
      target_link_libraries(${unittest} PRIVATE rdfindimpl
                                                Catch2::Catch2WithMain)
    endforeach()
  else()
    message(STATUS "catch2 found but could not be used")
  endif()
endif()
