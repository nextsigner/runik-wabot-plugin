#!/bin/sh
# Compila el plugin para Runik Linux y lo deja en lib/linux-x86_64/librunikwabot.so
# Se corre DENTRO de Alpine 3.24 (Qt 6.11.1): usa musl, así que no sirve para Ubuntu ni otras distribuciones con glibc.
#   apk add build-base qt6-qtdeclarative-dev go
set -e
cd "$(dirname "$0")"
AQUI=$(pwd)
mkdir -p bin/linux-x86_64
( cd wabot && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o ../bin/linux-x86_64/wabot . )
rm -rf build/linux
mkdir -p build/linux lib/linux-x86_64
( cd build/linux && qmake6 "$AQUI/runik-wabot-plugin.pro" CONFIG+=release && make -j"$(nproc)" )
cp -L build/linux/librunikwabot.so lib/linux-x86_64/librunikwabot.so
strip --strip-unneeded lib/linux-x86_64/librunikwabot.so
ls -la lib/linux-x86_64
