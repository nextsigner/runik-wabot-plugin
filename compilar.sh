#!/bin/sh
# Compila el plugin para Android, en 64 bits (arm64-v8a) y 32 bits (armeabi-v7a):
#   bin/<arquitectura>/wabot              el programa que habla con WhatsApp (Go)
#   lib/<arquitectura>/librunikwabot.so   la parte en Qt que lo arranca
#
# Uso, desde la carpeta del repositorio:
#   sh compilar.sh             -> todo. La primera vez, o si cambia src/ o la versión de Qt
#   sh compilar.sh wabot       -> solo wabot. Lo de siempre, cuando cambia wabot/
#   sh compilar.sh 64          -> todo, solo 64 bits
#   sh compilar.sh wabot 64    -> solo wabot, solo 64 bits (no necesita el NDK). También 32
#
# Necesita Go 1.26 o más nuevo, el NDK (para 32 bits y para la parte en Qt) y el MISMO Qt con el
# que se compila Runik. Si no los encuentra, indicarlos así:
#   QT=/ruta/a/Qt/6.11.1 ANDROID_NDK_ROOT=/ruta/al/ndk sh compilar.sh
set -e
cd "$(dirname "$0")"
AQUI=$(pwd)
VERSION="${VERSION:-6.11.1}"
QUE=todo
ARQS="64 32"
for a in "$@"; do
    case "$a" in
        wabot) QUE=wabot ;;
        64|32) ARQS="$a" ;;
        *) echo "Uso: sh compilar.sh [wabot] [64|32]"; exit 1 ;;
    esac
done
abi() { [ "$1" = 64 ] && echo arm64-v8a || echo armeabi-v7a; }

buscar_ndk() {
    if [ -z "$ANDROID_NDK_ROOT" ]; then
        for d in "$HOME/android-ndk-r27d" $(ls -d "$HOME"/Android/Sdk/ndk/* 2>/dev/null | sort -rV); do
            if [ -d "$d/toolchains/llvm" ]; then ANDROID_NDK_ROOT="$d"; break; fi
        done
    fi
    if [ -z "$ANDROID_NDK_ROOT" ] || [ ! -d "$ANDROID_NDK_ROOT" ]; then
        echo "compilar.sh: no encontré el NDK de Android."
        echo "Indicalo así: ANDROID_NDK_ROOT=/ruta/al/ndk sh compilar.sh"
        exit 1
    fi
    export ANDROID_NDK_ROOT
    export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}"
}

# ---------- wabot (Go) ----------
compilar_wabot() {   # $1 = 64 o 32
    A=$(abi "$1")
    echo "== wabot $A =="
    mkdir -p "bin/$A"
    if [ "$1" = 64 ]; then
        ( cd wabot && CGO_ENABLED=0 GOOS=android GOARCH=arm64 \
            go build -buildmode=pie -trimpath -ldflags="-s -w" -o "$AQUI/bin/$A/wabot" . )
    else
        # Go no compila Android de 32 bits sin el clang del NDK
        buscar_ndk
        CC32=$(ls "$ANDROID_NDK_ROOT"/toolchains/llvm/prebuilt/*/bin/armv7a-linux-androideabi24-clang 2>/dev/null | head -n 1)
        if [ -z "$CC32" ]; then
            echo "compilar.sh: no encontré el clang de 32 bits en $ANDROID_NDK_ROOT"
            exit 1
        fi
        ( cd wabot && CGO_ENABLED=1 GOOS=android GOARCH=arm GOARM=7 CC="$CC32" \
            go build -buildmode=pie -trimpath -ldflags="-s -w" -o "$AQUI/bin/$A/wabot" . )
    fi
    ls -la "bin/$A/wabot"
}

# ---------- parte en Qt ----------
compilar_qt() {   # $1 = 64 o 32
    A=$(abi "$1")
    [ "$1" = 64 ] && KIT=android_arm64_v8a || KIT=android_armv7
    buscar_ndk
    if [ -z "$QT" ]; then
        Q=$(find "$HOME" /opt -maxdepth 6 -path "*/$VERSION/android_*/bin/qmake" 2>/dev/null | head -n 1)
        [ -n "$Q" ] && QT=$(dirname "$(dirname "$(dirname "$Q")")")
    fi
    QMAKE="$QT/$KIT/bin/qmake"
    if [ ! -x "$QMAKE" ]; then
        echo "compilar.sh: no encontré el kit $KIT de Qt $VERSION."
        echo "Indicalo así: QT=/ruta/a/Qt/$VERSION sh compilar.sh"
        exit 1
    fi
    echo "== librunikwabot.so $A =="
    rm -rf "build/$A"
    mkdir -p "build/$A" "lib/$A"
    ( cd "build/$A" && "$QMAKE" "$AQUI/runik-wabot-plugin.pro" CONFIG+=release && make -j"$(nproc)" )
    SO=$(find "build/$A" -name 'librunikwabot*.so' -type f | head -n 1)
    if [ -z "$SO" ]; then
        echo "compilar.sh: no se generó la librería para $A"
        exit 1
    fi
    cp "$SO" "lib/$A/librunikwabot.so"
    STRIP=$(ls "$ANDROID_NDK_ROOT"/toolchains/llvm/prebuilt/*/bin/llvm-strip 2>/dev/null | head -n 1)
    if [ -n "$STRIP" ]; then "$STRIP" --strip-unneeded "lib/$A/librunikwabot.so"; fi
    ls -la "lib/$A/librunikwabot.so"
}

( cd wabot && go mod tidy )   # baja las librerías de Go que falten
for x in $ARQS; do
    compilar_wabot "$x"
    if [ "$QUE" = todo ]; then compilar_qt "$x"; fi
done

echo
echo "Listo. Para que Runik lo descargue:"
[ "$QUE" = todo ] && SUBIR="bin lib" || SUBIR="bin"
echo "  git add $SUBIR && git commit -m 'Plugin compilado' && git push"
