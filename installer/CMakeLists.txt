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
)

target_compile_options(shasta-installer PRIVATE -Wall -Wextra -Wno-unused-parameter)
target_link_libraries(shasta-installer PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets)

install(TARGETS shasta-installer RUNTIME DESTINATION /opt/shasta-installer)
install(PROGRAMS scripts/shasta-install-backend.sh DESTINATION /usr/local/bin)
install(PROGRAMS boot-config/shasta-kiosk-session.sh DESTINATION /usr/local/bin)
install(FILES boot-config/shasta-boot-router.service DESTINATION /etc/systemd/system)
install(FILES boot-config/sddm-installer-condition.conf DESTINATION /etc/systemd/system/sddm.service.d RENAME shasta-installer.conf)
install(FILES boot-config/hyperos-installer.sudoers DESTINATION /etc/sudoers.d RENAME hyperos-installer PERMISSIONS OWNER_READ GROUP_READ)
install(FILES boot-config/shasta-installer.desktop DESTINATION /usr/share/applications)
