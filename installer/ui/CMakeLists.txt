cmake_minimum_required(VERSION 3.16)
project(shasta-installer VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)
set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets)

add_executable(shasta-installer
    src/main.cpp
    src/Translations.hpp
    src/DiskManager.hpp
    src/DiskManager.cpp
    src/LiquidGlassWidgets.hpp
    src/LiquidGlassWidgets.cpp
    src/InstallerWindow.hpp
    src/InstallerWindow.cpp
    src/HelloPaths.hpp
    src/HelloView.hpp
    src/HelloView.cpp
)

# приветствие: его запускает apps/setup/hypersetup.py поверх своего окна
add_executable(hyper-hello src/helloMain.cpp src/HelloPaths.hpp src/HelloView.hpp src/HelloView.cpp src/LiquidGlassWidgets.hpp src/LiquidGlassWidgets.cpp)
target_link_libraries(hyper-hello PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets)

target_compile_options(shasta-installer PRIVATE -Wall -Wextra -Wno-unused-parameter)
target_link_libraries(shasta-installer PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets)

