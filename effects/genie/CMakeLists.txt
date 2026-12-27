# SPDX-FileCopyrightText: 2026 Embededly Inc.
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.20)
project(hyperlamp LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)   # заголовки KWin 6.6 требуют C++20 (std::span, concepts, operator<=>)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(ECM REQUIRED NO_MODULE)
# KWin ищет эффекты в каталоге плагинов Qt6 (/usr/lib/<arch>/qt6/plugins). Без этого плагин падал в /usr/lib/<arch>/plugins и KWin его не видел.
include(GNUInstallDirs)
set(KDE_INSTALL_PLUGINDIR "${CMAKE_INSTALL_LIBDIR}/qt6/plugins" CACHE PATH "Qt6 plugin dir" FORCE)
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${ECM_MODULE_PATH} ${ECM_KDE_MODULE_DIR})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets CorePrivate)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons)
find_package(KWin REQUIRED COMPONENTS kwineffects)
if(NOT CMAKE_LIBRARY_OUTPUT_DIRECTORY)
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")   # без этого kcoreaddons_add_plugin падает: "CMAKE_LIBRARY_OUTPUT_DIRECTORY is not set"
endif()
kcoreaddons_add_plugin(hyperlamp SOURCES hyperlamp.cpp hyperlamp.h main.cpp INSTALL_NAMESPACE "kwin/effects/plugins/")
target_link_libraries(hyperlamp KWin::kwin KF6::ConfigCore KF6::ConfigGui KF6::CoreAddons Qt6::CorePrivate)
