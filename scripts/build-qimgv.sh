#!/bin/bash
# This builds a complete qimgv-x64 package. Result is placed in qimgv/qimgv-x64_<version>
# Warning: Some stuff will be left over behind after building (C:/qt and C:/opencv-4.5.5-minimal)

#CFL='-ffunction-sections -fdata-sections -march=native -mtune=native -O3 -pipe'
CFL='-ffunction-sections -fdata-sections -O3 -pipe'
LDFL='-Wl,--gc-sections'

set -o pipefail
fail() { echo "::error::$1"; echo "ERROR: $1"; exit 1; }
warn() { echo "::warning::$1"; echo "WARNING: $1"; }

# MINGW_PREFIX (e.g. /mingw64) is set by the MSYS2 MINGW64 shell and is always right
if [[ -n "$MINGW_PREFIX" ]]; then
  MSYS_DIR="$MINGW_PREFIX"
elif [[ -z "$RUNNER_TEMP" ]]; then
  MSYS_DIR="C:/msys64/mingw64"
else
  MSYS_DIR="$(cd "$RUNNER_TEMP" && pwd)/msys64/mingw64"
fi
echo "MSYS_DIR=$MSYS_DIR"
CUSTOM_QT_DIR="C:/qt/5.15.3-mingw64-slim"
OPENCV_DIR="C:/opencv-minimal-4.5.5"
SCRIPTS_DIR=$(dirname $(readlink -f $0)) # this file's location (/path/to/qimgv/scripts)
SRC_DIR=$(dirname $SCRIPTS_DIR)
BUILD_DIR=$SRC_DIR/build
EXT_DIR=$SRC_DIR/_external
rm -rf "$EXT_DIR"
mkdir "$EXT_DIR"
MPV_DIR=$EXT_DIR/mpv

# ------------------------------------------------------------------------------
echo "PREPARING BUILD DIR"
rm -rf $BUILD_DIR
mkdir -p $BUILD_DIR

# ------------------------------------------------------------------------------
echo "UPDATING DEPENDENCY LIST"
wget --progress=dot:mega -O $BUILD_DIR/msys2-build-deps.txt https://raw.githubusercontent.com/easymodo/qimgv-deps-bin/main/msys2-build-deps.txt || fail "download failed"
wget --progress=dot:mega -O $BUILD_DIR/msys2-dll-deps.txt https://raw.githubusercontent.com/easymodo/qimgv-deps-bin/main/msys2-dll-deps.txt || fail "download failed"

# ------------------------------------------------------------------------------
echo "INSTALLING MSYS2 BUILD DEPS"
# The MINGW64 environment is being phased out by MSYS2 and its leaf packages are
# being removed (qt5-svg, exiv2, extra-cmake-modules are already gone), which
# makes a plain `pacman -S <whole list>` fail.
# - extra-cmake-modules is required by the AVIF and JPEG XL plugins, so it is
#   built from source below if msys2 no longer ships it.
# - anything that has vanished from msys2 is skipped with a warning.
# - exiv2 is built from source below if msys2 no longer ships it.
# - the prebuilt Qt (below) links against msys2 libs and needs them on PATH to run
#   (uic.exe fails with 0xc0000135 otherwise). qt5-base used to pull these in,
#   so list them explicitly in case qt5-base goes away too.
QT_RUNTIME_DEPS="mingw-w64-x86_64-double-conversion mingw-w64-x86_64-pcre2 mingw-w64-x86_64-zstd
    mingw-w64-x86_64-md4c mingw-w64-x86_64-libpng mingw-w64-x86_64-libjpeg-turbo mingw-w64-x86_64-zlib"
# extras needed to build exiv2 ourselves
EXIV2_BUILD_DEPS="mingw-w64-x86_64-expat mingw-w64-x86_64-brotli mingw-w64-x86_64-libiconv"
MSYS_DEPS=""
for pkg in $(tr -d '\r' < $BUILD_DIR/msys2-build-deps.txt) $QT_RUNTIME_DEPS $EXIV2_BUILD_DEPS; do
  if pacman -Si "$pkg" >/dev/null 2>&1 || [[ -n "$(pacman -Sg "$pkg" 2>/dev/null)" ]]; then
    MSYS_DEPS="$MSYS_DEPS $pkg"
  else
    case "$pkg" in
      # expected: built from source, shipped with the prebuilt Qt, or
      # already installed by setup-msys2 (p7zip)
      p7zip|mingw-w64-x86_64-extra-cmake-modules|mingw-w64-x86_64-qt5-svg|mingw-w64-x86_64-exiv2)
        echo "note: msys2 package not available, skipping: $pkg" ;;
      *) warn "msys2 package not available, skipping: $pkg" ;;
    esac
  fi
done
pacman -S $MSYS_DEPS --noconfirm --needed || fail "pacman failed to install build deps"
# the mingw64 dir only exists once the mingw packages are installed
[[ -d "$MSYS_DIR/bin" ]] || fail "MSYS2 mingw64 dir not found: $MSYS_DIR"

# ------------------------------------------------------------------------------
if [[ ! -f "$MSYS_DIR/share/ECM/cmake/ECMConfig.cmake" ]]; then
  echo "BUILDING EXTRA-CMAKE-MODULES"
  cd $EXT_DIR
  git clone --depth 1 --branch v5.116.0 https://github.com/KDE/extra-cmake-modules.git \
    && cmake -S extra-cmake-modules -B extra-cmake-modules/build -G Ninja \
         -DCMAKE_INSTALL_PREFIX=$MSYS_DIR -DBUILD_TESTING=OFF \
         -DBUILD_HTML_DOCS=OFF -DBUILD_MAN_DOCS=OFF -DBUILD_QTHELP_DOCS=OFF \
    && cmake --install extra-cmake-modules/build \
    || warn "could not install extra-cmake-modules, AVIF/JPEG XL plugins will fail"
  cd $SRC_DIR
fi

# ------------------------------------------------------------------------------
EXIV2_FLAG="-DEXIV2=ON"
if pkg-config --exists exiv2; then
  echo "EXIV2: using msys2 package $(pkg-config --modversion exiv2)"
else
  echo "BUILDING EXIV2 (no longer packaged for MINGW64)"
  cd $EXT_DIR
  if git clone --depth 1 --branch v0.28.5 https://github.com/Exiv2/exiv2.git \
     && cmake -S exiv2 -B exiv2/build -G Ninja \
          -DCMAKE_BUILD_TYPE=Release \
          -DCMAKE_INSTALL_PREFIX=$MSYS_DIR \
          -DBUILD_SHARED_LIBS=ON \
          -DEXIV2_ENABLE_XMP=ON -DEXIV2_ENABLE_BMFF=ON -DEXIV2_ENABLE_NLS=OFF \
          -DEXIV2_ENABLE_INIH=OFF -DEXIV2_ENABLE_VIDEO=OFF -DEXIV2_ENABLE_WEBREADY=OFF \
          -DEXIV2_BUILD_EXIV2_COMMAND=OFF -DEXIV2_BUILD_SAMPLES=OFF -DEXIV2_BUILD_UNIT_TESTS=OFF \
     && ninja -C exiv2/build install \
     && pkg-config --exists exiv2; then
    echo "EXIV2: built $(pkg-config --modversion exiv2)"
  else
    warn "could not build exiv2, building qimgv without exif support"
    EXIV2_FLAG="-DEXIV2=OFF"
  fi
  cd $SRC_DIR
fi

# ------------------------------------------------------------------------------
echo "GETTING Qt"
mkdir C:/qt
cd C:/qt
wget --progress=dot:mega -O 5.15.3-mingw64-slim.7z https://github.com/easymodo/qt-builds/releases/download/5.15.3-mingw64-slim/5.15.3-mingw64-slim.7z || fail "download failed"
7z x 5.15.3-mingw64-slim.7z -y || fail "extract failed"
rm 5.15.3-mingw64-slim.7z

# ------------------------------------------------------------------------------
echo "GETTING OpenCV"
mkdir $OPENCV_DIR
cd $OPENCV_DIR
wget --progress=dot:mega -O opencv-minimal-4.5.5-x64.7z https://github.com/easymodo/qimgv-deps-bin/releases/download/x64/opencv-minimal-4.5.5-x64.7z || fail "download failed"
7z x opencv-minimal-4.5.5-x64.7z -y || fail "extract failed"
rm opencv-minimal-4.5.5-x64.7z

# ------------------------------------------------------------------------------
echo "GETTING MPV"
mkdir $MPV_DIR
cd $MPV_DIR
wget --progress=dot:mega -O mpv-x64.7z https://github.com/easymodo/qimgv-deps-bin/releases/download/x64/mpv-x86_64-20230402-git-0f13c38.7z || fail "download failed"
7z x mpv-x64.7z -y || fail "extract failed"
rm mpv-x64.7z

# ------------------------------------------------------------------------------
# We are using prebuilt opencv but feel free to compile instead
#echo "BUILDING OPENCV"
#cd $EXT_DIR
#git clone --depth 1 --branch 4.5.5 https://github.com/opencv/opencv.git
#cd opencv
#rm -rf ./build
#cmake -S ./ -B build -G Ninja \
#    -DCMAKE_INSTALL_PREFIX="$OPENCV_DIR" \
#    -DCMAKE_BUILD_TYPE=Release \
#    -DBUILD_LIST='core,imgproc' \
#    -DWITH_1394=OFF \
#    -DWITH_VTK=OFF \
#    -DWITH_FFMPEG=OFF \
#    -DWITH_GSTREAMER=OFF \
#    -DWITH_DSHOW=OFF \
#    -DWITH_QUIRC=OFF \
#    -DBUILD_SHARED_LIBS=ON \
#    -DCMAKE_C_FLAGS="$CFL" -DCMAKE_CXX_FLAGS="$CFL" -DCMAKE_EXE_LINKER_FLAGS="$LDFL"
#ninja install -C build

# ------------------------------------------------------------------------------
echo "BUILDING"
#rm -rf $BUILD_DIR
sed -i 's|opencv4/||' $SRC_DIR/qimgv/3rdparty/QtOpenCV/cvmatandqimage.{h,cpp}
cmake -S $SRC_DIR -B $BUILD_DIR -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH=$CUSTOM_QT_DIR \
    -DOpenCV_DIR=$OPENCV_DIR \
    -DOPENCV_SUPPORT=ON \
    -DVIDEO_SUPPORT=ON \
    -DMPV_DIR=$MPV_DIR \
    $EXIV2_FLAG \
    -DCMAKE_CXX_FLAGS="$CFL" -DCMAKE_EXE_LINKER_FLAGS="$LDFL" || fail "cmake configure failed"
ninja -C $BUILD_DIR || fail "qimgv build failed"

# ------------------------------------------------------------------------------
echo "BUILDING IMAGEFORMATS"
# We are using libjxl from MSYS2 but feel free to compile instead
#cd $EXT_DIR
#git clone --depth 1 https://github.com/libjxl/libjxl.git --recursive
#cd libjxl
#rm -rf build
#cmake -S . -B build -G "Ninja" \
#    -DCMAKE_INSTALL_PREFIX=$MSYS_DIR \
#    -DCMAKE_BUILD_TYPE=Release -DJPEGXL_ENABLE_PLUGINS=OFF \
#    -DBUILD_TESTING=OFF -DJPEGXL_WARNINGS_AS_ERRORS=OFF \
#    -DJPEGXL_ENABLE_SJPEG=OFF -DJPEGXL_ENABLE_BENCHMARK=OFF \
#    -DJPEGXL_ENABLE_EXAMPLES=OFF -DJPEGXL_ENABLE_MANPAGES=OFF \
#    -DJPEGXL_FORCE_SYSTEM_BROTLI=ON
#ninja install -C build

# qt-jpegxl-image-plugin
cd $EXT_DIR
git clone --depth 1 https://github.com/novomesk/qt-jpegxl-image-plugin.git
cd qt-jpegxl-image-plugin
rm -rf build
cmake -S . -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DQT_MAJOR_VERSION=5 \
    -DCMAKE_PREFIX_PATH=$CUSTOM_QT_DIR
ninja -C build || warn "plugin build failed: $(basename $PWD)"

# qt-avif-image-plugin
cd $EXT_DIR
git clone https://github.com/novomesk/qt-avif-image-plugin
cd qt-avif-image-plugin
rm -rf build
cmake -S . -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DQT_MAJOR_VERSION=5 \
    -DCMAKE_PREFIX_PATH=$CUSTOM_QT_DIR
ninja -C build || warn "plugin build failed: $(basename $PWD)"

# QtApng
cd $EXT_DIR
git clone https://github.com/Skycoder42/QtApng.git
cd QtApng
rm -rf build
mkdir build && cd build
$CUSTOM_QT_DIR/bin/qmake.exe ..
mingw32-make -j4 || warn "plugin build failed: $(basename $(dirname $PWD))"

# qt-heif-image-plugin
cd $EXT_DIR
git clone https://github.com/jakar/qt-heif-image-plugin.git
cd qt-heif-image-plugin
rm -rf build
cmake -S . -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH=$CUSTOM_QT_DIR
ninja -C build || warn "plugin build failed: $(basename $PWD)"

# qtraw
cd $EXT_DIR
git clone https://gitlab.com/mardy/qtraw
cd qtraw
rm -rf build
mkdir build && cd build
$CUSTOM_QT_DIR/bin/qmake.exe .. DEFINES+="LIBRAW_WIN32_CALLS=1"
# build the plugin only, the tests are not needed
mingw32-make -j4 sub-src || warn "plugin build failed: $(basename $(dirname $PWD))"

# ------------------------------------------------------------------------------
echo "PACKAGING"
# 0 - prepare dir
cd $SRC_DIR
BUILD_NAME=qimgv-x64_$($SCRIPTS_DIR/version.sh)
PACKAGE_DIR=$SRC_DIR/$BUILD_NAME
rm -rf $PACKAGE_DIR
mkdir $PACKAGE_DIR

# 1 - copy qimgv build
cp $BUILD_DIR/qimgv/qimgv.exe $PACKAGE_DIR || fail "qimgv.exe not found in build dir"
mkdir $PACKAGE_DIR/plugins
cp $BUILD_DIR/plugins/player_mpv/player_mpv.dll $PACKAGE_DIR/plugins || fail "player_mpv.dll not found in build dir"
cp -r $BUILD_DIR/qimgv/translations/ $PACKAGE_DIR/ || warn "translations not found"

# 2 - copy qt dlls
cd $CUSTOM_QT_DIR/bin
cp Qt5Core.dll Qt5Gui.dll Qt5PrintSupport.dll Qt5Svg.dll Qt5Widgets.dll $PACKAGE_DIR || fail "Qt dlls missing"
cd $CUSTOM_QT_DIR/plugins
cp -r iconengines imageformats printsupport styles $PACKAGE_DIR
mkdir $PACKAGE_DIR/platforms
cp platforms/qwindows.dll $PACKAGE_DIR/platforms || fail "qwindows.dll missing"

# 3 - copy imageformats (non-fatal: a missing plugin only loses that format)
cp_plugin() { cp "$1" $PACKAGE_DIR/imageformats/ || warn "missing image plugin: $1"; }
cp_plugin $EXT_DIR/qt-jpegxl-image-plugin/build/bin/imageformats/libqjpegxl5.dll
cp_plugin $EXT_DIR/qt-avif-image-plugin/build/bin/imageformats/libqavif5.dll
cp_plugin $EXT_DIR/QtApng/build/plugins/imageformats/qapng.dll
cp_plugin $EXT_DIR/qt-heif-image-plugin/build/bin/imageformats/libqheif.dll
cp_plugin $EXT_DIR/qtraw/build/src/imageformats/qtraw.dll

# 4 - copy opencv & mpv
cd $OPENCV_DIR/x64/mingw/bin
cp libopencv_core455.dll libopencv_imgproc455.dll $PACKAGE_DIR || fail "opencv dlls missing"
cd $MPV_DIR/bin/x86_64
cp mpv.exe libmpv-2.dll $PACKAGE_DIR || fail "mpv files missing"

# 5 - copy msys dlls
# The upstream list has hardcoded versions (libraw-23.dll etc.) which go stale
# whenever MSYS2 updates a package, so: use the list as a baseline...
MSYS_DLLS=$(cat $BUILD_DIR/msys2-dll-deps.txt | tr -d '\r')
for dll in $MSYS_DLLS; do
  if [[ -f "$MSYS_DIR/bin/$dll" ]]; then
    cp "$MSYS_DIR/bin/$dll" $PACKAGE_DIR
  else
    echo "note: $dll from dll list not present in MSYS2 (version changed?)"
  fi
done
# ...and then ask ldd what the binaries really need, to pick up the rest.
cd $PACKAGE_DIR
for pass in 1 2 3; do
  for bin in qimgv.exe plugins/*.dll imageformats/*.dll *.dll; do
    ldd "$bin" 2>/dev/null | awk '/=>/ {print $3}' | grep -i "^$MSYS_DIR/" | while read -r dep; do
      [[ -f "$PACKAGE_DIR/$(basename "$dep")" ]] || { echo "ldd: adding $(basename "$dep") (needed by $bin)"; cp "$dep" $PACKAGE_DIR; }
    done
  done
done

# 6 - misc
mkdir $PACKAGE_DIR/cache
mkdir $PACKAGE_DIR/conf
mkdir $PACKAGE_DIR/thumbnails
cp -r $SRC_DIR/qimgv/distrib/mimedata/data $PACKAGE_DIR || fail "mimedata missing"

# 7 - verify, so we never publish a broken package
cd $PACKAGE_DIR
for f in qimgv.exe plugins/player_mpv.dll platforms/qwindows.dll Qt5Core.dll Qt5Widgets.dll libgcc_s_seh-1.dll libstdc++-6.dll libwinpthread-1.dll mpv.exe libmpv-2.dll; do
  [[ -f "$f" ]] || fail "package is incomplete, missing: $f"
done
echo "package contains $(ls -1 *.dll | wc -l) dlls"

cd $SRC_DIR
echo "PACKAGING DONE"
