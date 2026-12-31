# runik-wabot-plugin

Plugin para [Runik](https://github.com/nextsigner/runik) que conecta las apps hechas en QML con
**WhatsApp**: mandar mensajes y encuestas a un grupo, y recibir los mensajes y los votos. Lo usa el
juego [turf](https://github.com/nextsigner/turf) para las apuestas y las preguntas.

Runik es una aplicación de Android que abre apps hechas en QML desde GitHub. El que habla con WhatsApp
es **wabot**, un programa hecho en Go con [whatsmeow](https://github.com/tulir/whatsmeow). Antes venía
solo dentro de la APK de Runik. Con este plugin se descarga aparte, así que se puede actualizar **sin
compilar ni publicar otra vez Runik**.

## Probarlo

1. **Instalar Runik** desde [Runik Releases](https://github.com/nextsigner/runik/releases/latest):
   - `..._arm64-v8a.apk`: celulares de 64 bits, casi todos los actuales.
   - `..._armeabi-v7a.apk`: equipos de 32 bits, como algunas radios Android de auto.
2. Abrir Runik, escribir `https://github.com/nextsigner/runik-wabot-plugin` y tocar **Actualizar**. Son
   varios MB: conviene usar Wi-Fi.
3. Tienen que quedar en verde los 4 pasos. La prueba no vincula nada ni toca la sesión de WhatsApp de
   las otras apps.

## Compilar

Con el **mismo Qt que Runik** (6.11.1), Go 1.26 o más nuevo y el NDK de Android:

```sh
git pull
sh compilar.sh             # todo: la primera vez, o si cambia src/ o la versión de Qt
git add bin lib
git commit -m "Plugin compilado"
git push
```

Cuando solo cambia wabot, que es lo habitual:

```sh
git pull
sh compilar.sh wabot
git add bin
git commit -m "wabot compilado"
git push
```

Runik usa el wabot nuevo apenas se actualiza el plugin, sin reiniciar.

## Usarlo en una app

```qml
import QtQuick

Window {
    id: app
    visible: true
    property var bot: null

    Component.onCompleted: {
        if (plugins.cargar("runik-wabot-plugin")) { crear(); return }
        plugins.instalado.connect(function (nombre, ok, error) {
            if (nombre !== "runik-wabot-plugin") return
            if (ok) crear(); else console.log(error)
        })
        plugins.instalar("runik-wabot-plugin")
    }
    function crear() {
        bot = Qt.createQmlObject("import runik.Wabot; Wabot { }", app)
        if (!bot.iniciar(plugins.carpeta("runik-wabot-plugin"), unik.getPath(4) + "/wabot"))
            console.log(bot.error)
    }
}
```

El `import` va dentro de `createQmlObject`, después de cargar el plugin: si está arriba del archivo,
la app no abre.

| Miembro | Qué es |
|---|---|
| `iniciar(carpeta, datos, puerto)` | Arranca wabot. `carpeta`: la del plugin. `datos`: dónde guarda la sesión. `puerto`: 8081 si no se indica. |
| `detener()` | Lo cierra. También se cierra solo al cerrar la app. |
| `corriendo` | Verdadero mientras el programa está abierto. |
| `error`, `registro` | El último error, y lo último que escribió wabot. |
| `terminado(codigo)` | Señal: wabot se cerró. |

Con wabot andando, la app le habla por HTTP en `http://127.0.0.1:8081`: vincular, grupos, mensajes,
encuestas y votos. Está todo en
[WHATSAPP.md](https://github.com/nextsigner/runik/blob/main/WHATSAPP.md). Con la misma carpeta de
datos que el wabot de la APK (`unik.getPath(4) + "/wabot"`) no hay que volver a vincular, pero no
pueden estar los dos abiertos a la vez.

## Cómo arranca

Desde Android 10 no se puede ejecutar un programa guardado en la carpeta privada de una app. El plugin
copia wabot ahí y le pide al cargador del sistema (`/system/bin/linker64`, o `linker` en 32 bits) que lo
abra, igual que hace Termux.

## Aviso

No es la API oficial de WhatsApp: WhatsApp podría bloquear la cuenta que se usa.

## Runik Linux

También está compilado para Runik Linux (Alpine 3.24, `linux-x86_64`). Además de la librería, lleva el programa `bin/linux-x86_64/wabot`.

Se compila dentro de Alpine 3.24 con `sh compilar_linux.sh`. No sirve para Ubuntu ni otras distribuciones con glibc.
