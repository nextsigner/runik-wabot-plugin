# Plugin de WhatsApp (wabot) para Runik. Se carga en tiempo de ejecución.
# Compilar con el mismo Qt que Runik (6.11.1): sh compilar.sh. Ver README.md
TEMPLATE = lib
CONFIG += plugin c++17 hide_symbols release
CONFIG -= debug debug_and_release
QT = core qml
TARGET = runikwabot

HEADERS += src/wabotqml.h src/plugin.h
SOURCES += src/wabotqml.cpp src/plugin.cpp
OTHER_FILES += plugin.json README.md compilar.sh main.qml wabot/main.go

android {
    # Páginas de 16k (Android 15/16), igual que Runik
    QMAKE_LFLAGS += -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384
}
