# macOS packaging and deployment steps

if(BUILD_CLI_ONLY)
    # CLI-only build: simple executable, no app bundle
    message(STATUS "Building CLI-only version for macOS")
else()
    # GUI build: create app bundle
    # Set application name with proper spacing
    set(APP_NAME "${PROJECT_NAME}")

    # Set all required bundle properties
    set(MACOSX_BUNDLE_BUNDLE_NAME "${APP_NAME}")
    set(MACOSX_BUNDLE_EXECUTABLE_NAME "${PROJECT_NAME}")
    set(MACOSX_BUNDLE_GUI_IDENTIFIER "net.zededa.eve-imager")
    set(MACOSX_BUNDLE_ICON_FILE "AppIcon")
    string(TIMESTAMP CURRENT_YEAR "%Y")
    set(MACOSX_BUNDLE_COPYRIGHT "Copyright © 2025-${CURRENT_YEAR} ZEDEDA, Inc.")

    set_target_properties(${PROJECT_NAME} PROPERTIES MACOSX_BUNDLE YES)

    set(APP_BUNDLE_PATH "${CMAKE_BINARY_DIR}/${PROJECT_NAME}.app")
    set(DMG_PATH "${CMAKE_BINARY_DIR}/${APP_NAME}.dmg")

    # Extra (non-version) variables for Info.plist.in — the MACOSX_BUNDLE_*_VERSION
    # vars are set at build time from IMAGER_VERSION_STR by the template itself.
    set(_plist_extra_vars "${CMAKE_CURRENT_BINARY_DIR}/plist_extra_vars.cmake")
    file(WRITE "${_plist_extra_vars}"
        "set(MACOSX_BUNDLE_BUNDLE_NAME \"${MACOSX_BUNDLE_BUNDLE_NAME}\")\n"
        "set(MACOSX_BUNDLE_EXECUTABLE_NAME \"${MACOSX_BUNDLE_EXECUTABLE_NAME}\")\n"
        "set(MACOSX_BUNDLE_GUI_IDENTIFIER \"${MACOSX_BUNDLE_GUI_IDENTIFIER}\")\n"
        "set(MACOSX_BUNDLE_BUNDLE_VERSION \"\${IMAGER_VERSION_STR}\")\n"
        "set(MACOSX_BUNDLE_SHORT_VERSION_STRING \"\${IMAGER_VERSION_STR}\")\n"
        "set(MACOSX_BUNDLE_LONG_VERSION_STRING \"\${IMAGER_VERSION_STR}\")\n"
        "set(MACOSX_BUNDLE_ICON_FILE \"${MACOSX_BUNDLE_ICON_FILE}\")\n"
        "set(MACOSX_BUNDLE_COPYRIGHT \"${MACOSX_BUNDLE_COPYRIGHT}\")\n"
    )

    # Generate Info.plist at build time so version is always fresh
    add_custom_command(
        OUTPUT "${CMAKE_BINARY_DIR}/Info.plist"
        COMMAND ${CMAKE_COMMAND}
            -DVERSION_VARS_FILE=${IMAGER_VERSION_VARS}
            -DEXTRA_VARS_FILE=${_plist_extra_vars}
            -DINPUT=${CMAKE_CURRENT_SOURCE_DIR}/mac/Info.plist.in
            -DOUTPUT=${CMAKE_BINARY_DIR}/Info.plist
            -P ${CONFIGURE_VERSIONED_SCRIPT}
        DEPENDS
            ${IMAGER_VERSION_VARS}
            ${CMAKE_CURRENT_SOURCE_DIR}/mac/Info.plist.in
        COMMENT "Configuring Info.plist with build-time version"
        VERBATIM
    )
    add_custom_target(generate_plist DEPENDS "${CMAKE_BINARY_DIR}/Info.plist")
    add_dependencies(generate_plist generate_version)
    add_dependencies(${PROJECT_NAME} generate_plist)

add_custom_command(TARGET ${PROJECT_NAME} PRE_BUILD
    COMMAND ${CMAKE_COMMAND} -E echo "Cleaning up previous macOS DMG files..."
    COMMAND ${CMAKE_COMMAND} -E remove -f "${DMG_PATH}"
    COMMAND sh -c "rm -f '${CMAKE_BINARY_DIR}/${APP_NAME}'-*.dmg"
    COMMENT "Cleaning previous macOS build artifacts"
)

add_custom_command(TARGET ${PROJECT_NAME} PRE_LINK
    COMMAND ${CMAKE_COMMAND} -E echo "Ensuring app bundle directories exist..."
    COMMAND ${CMAKE_COMMAND} -E make_directory "${APP_BUNDLE_PATH}"
    COMMAND ${CMAKE_COMMAND} -E make_directory "${APP_BUNDLE_PATH}/Contents"
    COMMAND ${CMAKE_COMMAND} -E make_directory "${APP_BUNDLE_PATH}/Contents/MacOS"
    COMMAND ${CMAKE_COMMAND} -E make_directory "${APP_BUNDLE_PATH}/Contents/Resources"
    # macdeployqt only adds: what an earlier Qt deployed would otherwise ship.
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Frameworks"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/PlugIns"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml"
    COMMENT "Creating app bundle directory structure"
)

add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy "${CMAKE_BINARY_DIR}/Info.plist" "${APP_BUNDLE_PATH}/Contents/Info.plist"
    COMMENT "Installing custom Info.plist"
)

find_program(MACDEPLOYQT "macdeployqt" PATHS "${Qt6_ROOT}/bin")
if (NOT MACDEPLOYQT)
    message(FATAL_ERROR "Unable to locate macdeployqt in ${Qt6_ROOT}/bin - ensure Qt was built with tools")
endif()
message(STATUS "Using macdeployqt: ${MACDEPLOYQT}")

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E echo "Deploying Qt dependencies..."
    COMMAND "${MACDEPLOYQT}" "${APP_BUNDLE_PATH}" -qmldir="${CMAKE_CURRENT_SOURCE_DIR}" -always-overwrite
    COMMENT "Deploying Qt dependencies"
)

# Pruning commands kept verbatim from original CMakeLists
add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2fusionstyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2fusionstyleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2universalstyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2universalstyleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2imaginestyleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2imaginestyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2iosstyleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2iosstyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2macosstyleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2macosstyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2fluentwinui3styleimplplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2fluentwinui3styleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquickcontrols2nativestyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtquicknativestyleplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libquicktestplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqmldesignsupportplugin.dylib"
    COMMENT "Removing unused QuickControls2 style plugins (keeping Material + Basic fallback)"
)

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbstylesplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbcomponentsplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbsettingsplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkblayoutsplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbpluginsplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbhangulplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbtcimeplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbbuiltinstylesplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbpinyinplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libvirtualkeyboardplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbthaiplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqtvkbopenwnnplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/platforminputcontexts/libqtvirtualkeyboardplugin.dylib"
    COMMENT "Removing virtual keyboard plugins (already disabled at runtime)"
)

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/PlugIns/sqldrivers"
    COMMENT "Removing SQL driver plugins directory (not needed for imager)"
)

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/tls/libqopensslbackend.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/tls/libqcertonlybackend.dylib"
    COMMENT "Removing OpenSSL TLS backends (keeping native macOS SecureTransport only)"
)

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/imageformats/libqtiff.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/imageformats/libqwebp.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/imageformats/libqgif.dylib"
    COMMENT "Removing unused image format plugins if present"
)

# Remove QtWidgets and dependent style/platform plugins (not used by this QML app)
add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    # QWidget style plugin (unused in Qt Quick app)
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/styles/libqmacstyle.dylib"
    # Qt Labs Platform QML plugin and backing library (pulls in QtWidgets)
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/liblabsplatformplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsPlatform.6.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsPlatform.dylib"
    # Other Qt Labs QML plugins and their backing libraries (unused)
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/liblabsanimationplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/libqmlsettingsplugin.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsAnimation.6.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsAnimation.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsSettings.6.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6LabsSettings.dylib"
    # Finally remove QtWidgets dylibs themselves
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6Widgets.6.dylib"
    COMMAND ${CMAKE_COMMAND} -E remove -f "${APP_BUNDLE_PATH}/Contents/Frameworks/libQt6Widgets.dylib"
    COMMENT "Removing QtWidgets and dependent plugins"
)

add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/Fusion"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/Universal"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/Imagine"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/iOS"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/macOS"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/FluentWinUI3"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/designer"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/Controls/Native"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/NativeStyle"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQml/DesignSupport"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtQuick/VirtualKeyboard"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/QtTest"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/Qt/test"
    COMMAND ${CMAKE_COMMAND} -E remove_directory "${APP_BUNDLE_PATH}/Contents/Resources/qml/Assets"
    COMMAND /bin/sh -c "find \"${APP_BUNDLE_PATH}/Contents/Resources/qml\" -type d -name 'objects-*' -prune -exec rm -rf {} +"
    COMMENT "Removing unused QML theme directories and modules (keeping Material theme + Basic fallback)"
)

# Modules the UI never imports. macdeployqt puts their plugins in PlugIns/quick,
# which still load the backing libraries, so both halves have to go.
# ZFlash keeps QtQuick/Effects (the blur behind dialogs in main.qml) and
# QtQuick/Shapes (the vector icons in ImIcon.qml), which upstream prunes.
set(_unused_qml_modules
    QtQuick/Dialogs QtQuick/Particles
    QtQuick/VectorImage QtQuick/tooling QtQml/XmlListModel)
set(_unused_qml_plugins
    qtquickdialogsplugin qtquickdialogs2quickimplplugin particlesplugin
    qquickvectorimageplugin
    qquickvectorimagehelpersplugin quicktoolingplugin qmlxmllistmodelplugin)
set(_prune_qml_cmds)
foreach(_m IN LISTS _unused_qml_modules)
    list(APPEND _prune_qml_cmds COMMAND ${CMAKE_COMMAND} -E remove_directory
        "${APP_BUNDLE_PATH}/Contents/Resources/qml/${_m}")
endforeach()
foreach(_p IN LISTS _unused_qml_plugins)
    list(APPEND _prune_qml_cmds COMMAND ${CMAKE_COMMAND} -E remove -f
        "${APP_BUNDLE_PATH}/Contents/PlugIns/quick/lib${_p}.dylib")
endforeach()
add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    ${_prune_qml_cmds}
    COMMENT "Removing QML modules the UI does not import"
)

# Runs after every prune above: it removes the libraries they leave unloaded.
add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND /bin/sh "${CMAKE_CURRENT_SOURCE_DIR}/mac/prune_unlinked_libs.sh" "${APP_BUNDLE_PATH}"
    COMMENT "Removing Qt libraries nothing in the bundle loads"
)

# Install both the native appearance catalog and the legacy fallback after macdeployqt.
set(PRECOMPILED_ICNS "${CMAKE_CURRENT_SOURCE_DIR}/icons/AppIcon-compiled.icns")
set(PRECOMPILED_CAR "${CMAKE_CURRENT_SOURCE_DIR}/icons/AppIcon-compiled.car")
if(EXISTS "${PRECOMPILED_ICNS}" AND EXISTS "${PRECOMPILED_CAR}")
    set_property(TARGET ${PROJECT_NAME} APPEND PROPERTY LINK_DEPENDS
        "${PRECOMPILED_ICNS}" "${PRECOMPILED_CAR}")
    add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy "${PRECOMPILED_ICNS}" "${APP_BUNDLE_PATH}/Contents/Resources/AppIcon.icns"
        COMMAND ${CMAKE_COMMAND} -E copy "${PRECOMPILED_CAR}" "${APP_BUNDLE_PATH}/Contents/Resources/Assets.car"
        COMMENT "Installing Classic icon and appearance variants"
        VERBATIM
    )
else()
    message(FATAL_ERROR "Missing macOS icon assets. Run src/icons/generate-app-icons.py and src/icons/compile-icon.sh.")
endif()

# The Dock loads this AppKit-only bundle even when ZFlash isn't running.
add_library(ZFlashDockTile MODULE mac/ZFlashDockTile.m)
set_target_properties(ZFlashDockTile PROPERTIES PREFIX "" SUFFIX "" AUTOMOC OFF AUTOUIC OFF AUTORCC OFF)
target_compile_options(ZFlashDockTile PRIVATE -fobjc-arc)
target_link_libraries(ZFlashDockTile PRIVATE "${Cocoa}")
set(DOCK_TILE_DIR "${APP_BUNDLE_PATH}/Contents/PlugIns/ZFlash.docktileplugin/Contents")
set(DOCK_TILE_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/mac/DockTileInfo.plist")
file(GLOB DOCK_TILE_ICONS CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/icons/app-icon*.svg")
set_property(TARGET ${PROJECT_NAME} APPEND PROPERTY LINK_DEPENDS
    "$<TARGET_FILE:ZFlashDockTile>" "${DOCK_TILE_PLIST}" ${DOCK_TILE_ICONS})
add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory "${DOCK_TILE_DIR}/MacOS" "${DOCK_TILE_DIR}/Resources"
    COMMAND ${CMAKE_COMMAND} -E copy "$<TARGET_FILE:ZFlashDockTile>" "${DOCK_TILE_DIR}/MacOS/ZFlashDockTile"
    COMMAND ${CMAKE_COMMAND} -E copy "${DOCK_TILE_PLIST}" "${DOCK_TILE_DIR}/Info.plist"
    COMMAND ${CMAKE_COMMAND} -E copy ${DOCK_TILE_ICONS} "${DOCK_TILE_DIR}/Resources"
    COMMENT "Installing ZFlash Dock tile plug-in"
    VERBATIM
)

# MUST be the LAST POST_BUILD step: remove broken symlinks (left by pruning),
# clear extended attributes, then re-seal the bundle with an ad-hoc signature
# so macOS code-signature validation passes at launch.
add_custom_command(TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND /bin/sh "${CMAKE_CURRENT_SOURCE_DIR}/mac/sign_bundle.sh" "${APP_BUNDLE_PATH}"
    COMMENT "Removing broken symlinks and re-signing app bundle (ad-hoc)"
)

# Extra (non-version) variables needed by DMG shell scripts
set(_dmg_extra_vars "${CMAKE_CURRENT_BINARY_DIR}/dmg_extra_vars.cmake")
file(WRITE "${_dmg_extra_vars}"
    "set(CMAKE_PROJECT_NAME \"${CMAKE_PROJECT_NAME}\")\n"
    "set(CMAKE_BINARY_DIR \"${CMAKE_BINARY_DIR}\")\n"
    "set(CMAKE_CURRENT_SOURCE_DIR \"${CMAKE_CURRENT_SOURCE_DIR}\")\n"
    "set(CMAKE_COMMAND \"${CMAKE_COMMAND}\")\n"
    "set(Qt6_ROOT \"${Qt6_ROOT}\")\n"
    "set(QT_DIR \"${QT_DIR}\")\n"
    "set(CMAKE_PREFIX_PATH \"${CMAKE_PREFIX_PATH}\")\n"
    "set(IMAGER_SIGNING_IDENTITY \"${IMAGER_SIGNING_IDENTITY}\")\n"
    "set(IMAGER_NOTARIZE_APP \"${IMAGER_NOTARIZE_APP}\")\n"
    "set(IMAGER_NOTARIZE_KEYCHAIN_PROFILE \"${IMAGER_NOTARIZE_KEYCHAIN_PROFILE}\")\n"
    "set(APP_NAME \"${APP_NAME}\")\n"
    # Same name as the unsigned DMG (CreateUnsignedDMG.cmake); the version is
    # filled in at build time from the version vars file.
    "set(FINAL_DMG_PATH \"${CMAKE_BINARY_DIR}/${APP_NAME}-\${IMAGER_VERSION_STR}.dmg\")\n"
    "set(RPI_IMAGER_SBOM_INPUTS \"${RPI_IMAGER_SBOM_INPUTS}\")\n"
    "set(RPI_IMAGER_SBOM_GENERATOR \"${RPI_IMAGER_SBOM_GENERATOR}\")\n"
)

if(IMAGER_SIGNED_APP)
    if(IMAGER_SIGNING_IDENTITY)
        # Generate shell scripts at build time so version is always fresh
        add_custom_command(
            OUTPUT "${CMAKE_BINARY_DIR}/create_styled_dmg.sh"
            COMMAND ${CMAKE_COMMAND}
                -DVERSION_VARS_FILE=${IMAGER_VERSION_VARS}
                -DEXTRA_VARS_FILE=${_dmg_extra_vars}
                -DINPUT=${CMAKE_CURRENT_SOURCE_DIR}/mac/create_styled_dmg.sh.in
                -DOUTPUT=${CMAKE_BINARY_DIR}/create_styled_dmg.sh
                -P ${CONFIGURE_VERSIONED_SCRIPT}
            COMMAND chmod +x "${CMAKE_BINARY_DIR}/create_styled_dmg.sh"
            DEPENDS
                ${IMAGER_VERSION_VARS}
                ${CMAKE_CURRENT_SOURCE_DIR}/mac/create_styled_dmg.sh.in
            COMMENT "Configuring create_styled_dmg.sh with build-time version"
            VERBATIM
        )
        add_custom_command(
            OUTPUT "${CMAKE_BINARY_DIR}/macos_post_build.sh"
            COMMAND ${CMAKE_COMMAND}
                -DVERSION_VARS_FILE=${IMAGER_VERSION_VARS}
                -DEXTRA_VARS_FILE=${_dmg_extra_vars}
                -DINPUT=${CMAKE_CURRENT_SOURCE_DIR}/mac/macos_post_build.sh.in
                -DOUTPUT=${CMAKE_BINARY_DIR}/macos_post_build.sh
                -P ${CONFIGURE_VERSIONED_SCRIPT}
            COMMAND chmod +x "${CMAKE_BINARY_DIR}/macos_post_build.sh"
            DEPENDS
                ${IMAGER_VERSION_VARS}
                ${CMAKE_CURRENT_SOURCE_DIR}/mac/macos_post_build.sh.in
            COMMENT "Configuring macos_post_build.sh with build-time version"
            VERBATIM
        )
        add_custom_target(dmg
            COMMAND "${CMAKE_BINARY_DIR}/macos_post_build.sh"
            DEPENDS ${PROJECT_NAME}
                "${CMAKE_BINARY_DIR}/create_styled_dmg.sh"
                "${CMAKE_BINARY_DIR}/macos_post_build.sh"
            COMMENT "Creating signed macOS DMG"
            VERBATIM)
    else()
        message(FATAL_ERROR "Signing requested, but no signing identity provided")
    endif()
else()
    # Unsigned DMG: use a CMake script so the filename gets the build-time version
    add_custom_target(dmg
        COMMAND ${CMAKE_COMMAND}
            "-DVERSION_VARS_FILE=${IMAGER_VERSION_VARS}"
            "-DAPP_NAME=${APP_NAME}"
            "-DAPP_BUNDLE_PATH=${APP_BUNDLE_PATH}"
            "-DBUILD_DIR=${CMAKE_BINARY_DIR}"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/CreateUnsignedDMG.cmake"
        DEPENDS ${PROJECT_NAME}
        COMMENT "Creating macOS DMG"
        VERBATIM)
endif()

    # The bundle carries the SBOM in Contents/Resources/sbom. The signed path
    # rewrites it, and writes the copy beside the DMG, in create_styled_dmg.sh.
    add_dependencies(dmg rpi_imager_sbom)
    if(NOT IMAGER_SIGNED_APP)
        set(_dmg_stem "imager_@IMAGER_FILE_VERSION@")
        add_custom_command(TARGET dmg POST_BUILD
            COMMAND ${CMAKE_COMMAND}
                "-DSBOM_INPUTS=${RPI_IMAGER_SBOM_INPUTS}"
                "-DSBOM_COPY_DIRS="
                "-DSBOM_OUTPUT_DIR=${CMAKE_BINARY_DIR}"
                "-DSBOM_ARTEFACT=${CMAKE_BINARY_DIR}/${_dmg_stem}.dmg"
                "-DSBOM_LIFECYCLE=post-build"
                -P "${RPI_IMAGER_SBOM_GENERATOR}"
            COMMENT "Writing the SBOM beside the DMG"
            VERBATIM)
    endif()

    message(STATUS "Added 'dmg' target to build the macOS DMG installer")
endif() # BUILD_CLI_ONLY


