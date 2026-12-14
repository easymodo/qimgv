#include "appversion.h"

// The version is defined once, in project(VERSION ...) of the root CMakeLists.txt
QVersionNumber appVersion(APP_VERSION_MAJOR, APP_VERSION_MINOR, APP_VERSION_PATCH);
