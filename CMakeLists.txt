cmake_minimum_required(VERSION 3.21)
project(omacalc LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Network DBus Test)

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB omacalc_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM omacalc_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(omacalc_core STATIC ${omacalc_sources})
target_include_directories(omacalc_core PUBLIC src)
target_link_libraries(omacalc_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Network Qt6::DBus)
target_compile_options(omacalc_core PUBLIC -Wall -Wextra)

# Localized currency names for the picker when ICU is available (it ships
# with Qt on most distros); without it the picker shows symbol + code only.
find_package(Qt6 QUIET COMPONENTS Multimedia)
if(Qt6Multimedia_FOUND)
  target_link_libraries(omacalc_core PUBLIC Qt6::Multimedia)
  target_compile_definitions(omacalc_core PUBLIC OMACALC_HAVE_SOUND)
endif()

find_package(ICU QUIET COMPONENTS uc)
if(ICU_FOUND)
  target_link_libraries(omacalc_core PUBLIC ICU::uc)
  target_compile_definitions(omacalc_core PUBLIC OMACALC_HAVE_ICU)
endif()

add_executable(omacalc src/main.cpp src/resources.qrc)
target_link_libraries(omacalc PRIVATE omacalc_core)

enable_testing()
add_executable(omacalc_tests tests/omacalc_tests.cpp)
target_link_libraries(omacalc_tests PRIVATE omacalc_core Qt6::Test)
add_test(NAME omacalc_tests COMMAND omacalc_tests)
set_tests_properties(omacalc_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
