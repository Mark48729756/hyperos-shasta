# SPDX-FileCopyrightText: 2026 Embededly Inc.
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.20)
project(hyperdockglass LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)   # заголовки KWin 6.6 требуют C++20
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(ECM REQUIRED NO_MODULE)
include(GNUInstallDirs)
set(KDE_INSTALL_PLUGINDIR "${CMAKE_INSTALL_LIBDIR}/qt6/plugins" CACHE PATH "Qt6 plugin dir" FORCE)
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${ECM_MODULE_PATH} ${ECM_KDE_MODULE_DIR})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets DBus CorePrivate)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons)
find_package(KWin REQUIRED COMPONENTS kwineffects)
find_package(epoxy REQUIRED)
if(NOT CMAKE_LIBRARY_OUTPUT_DIRECTORY)
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
endif()

# версия KWin как число (как в эффекте скругления): от неё зависит имя шейдера (с 6.7 нужен core-профиль) и тип drawWindow
string(REPLACE "." ";" _v "${KWin_VERSION}")
list(GET _v 0 _maj)
list(GET _v 1 _min)
list(LENGTH _v _n)
if(_n GREATER 2)
    list(GET _v 2 _pat)
else()
    set(_pat 0)
endif()
math(EXPR KWIN_VERNUM "(${_maj} << 16) | (${_min} << 8) | ${_pat}")

kcoreaddons_add_plugin(hyperdockglass SOURCES hyperdockglass.cpp hyperdockglass.h main.cpp INSTALL_NAMESPACE "kwin/effects/plugins/")
target_compile_definitions(hyperdockglass PRIVATE KWIN_PLUGIN_VERSION_NUM=${KWIN_VERNUM})
target_link_libraries(hyperdockglass KWin::kwin KF6::ConfigCore KF6::ConfigGui KF6::CoreAddons Qt6::CorePrivate epoxy::epoxy)

# прокрутка с зажатым колесом: отдельный модуль, чтобы его сбой не задел стекло
kcoreaddons_add_plugin(hyperscroll SOURCES hyperscroll.cpp INSTALL_NAMESPACE "kwin/plugins")
target_link_libraries(hyperscroll KWin::kwin KF6::CoreAddons)

# снимки экрана (apps/shot): отдельная программа, которой KWin разрешает снимать
add_executable(hyper-grab grab.cpp)
target_link_libraries(hyper-grab Qt6::Core Qt6::Gui Qt6::DBus)
install(TARGETS hyper-grab DESTINATION lib/hyperos)

install(FILES shaders/hyperdockglass.frag shaders/hyperdockglass_core.frag
    shaders/hyperglass_down.frag shaders/hyperglass_down_core.frag shaders/hyperglass_up.frag shaders/hyperglass_up_core.frag
    shaders/hypertheme.frag shaders/hypertheme_core.frag DESTINATION "${KDE_INSTALL_DATADIR}/kwin/shaders")
