import QtQuick

// Prueba de runik-wabot-plugin: abrir este repositorio con Runik (Actualizar) y mirar los 4 pasos.
// Usa una carpeta y un puerto aparte, así no toca la vinculación de WhatsApp de turf.
Window {
    id: app
    visible: true
    width: 540
    height: 960
    visibility: Qt.platform.os === 'android' ? Window.FullScreen : Window.Windowed
    title: "Plugin de WhatsApp"
    color: 'black'

    readonly property string nombrePlugin: "runik-wabot-plugin"
    readonly property int puerto: 8082
    property int fs: Math.min(width, height) * 0.06
    property var bot: null
    property string estado: "Probando…"
    // 0 falta, 1 bien, 2 mal
    property var pasos: [0, 0, 0, 0]
    readonly property var titulos: ["Runik cargó el plugin", "Android dejó arrancar wabot", "wabot responde", "wabot llegó a WhatsApp"]
    property string version: ""
    property int espera: 0

    function paso(i, v) { let p = pasos.slice(); p[i] = v; pasos = p }
    function fallo(i, texto) { paso(i, 2); estado = texto; reloj.stop() }

    Component.onCompleted: Qt.callLater(probar)
    Component.onDestruction: if (bot) bot.detener()

    function probar() {
        reloj.stop()
        pasos = [0, 0, 0, 0]; version = ""; espera = 0; estado = "Probando…"
        if (typeof plugins === 'undefined') { fallo(0, "Esta versión de Runik no carga plugins. Hay que instalar la APK nueva."); return }
        if (!plugins.cargar(nombrePlugin)) { fallo(0, plugins.error); return }
        if (!bot) {
            try { bot = Qt.createQmlObject('import runik.Wabot; Wabot { }', app, 'bot') }
            catch (e) { fallo(0, "No se pudo crear Wabot: " + e); return }
        }
        paso(0, 1)
        bot.detener()
        if (!bot.iniciar(plugins.carpeta(nombrePlugin), unik.getPath(4) + "/wabot_prueba", puerto)) { fallo(1, bot.error); return }
        reloj.start()
    }
    Timer {
        id: reloj
        interval: 1000; repeat: true
        onTriggered: {
            app.espera++
            // si el cargador no lo pudo abrir, el programa termina enseguida
            if (!app.bot.corriendo) { app.fallo(app.pasos[1] === 1 ? 2 : 1, app.bot.error); return }
            if (app.espera > 45) { app.fallo(app.pasos[2] === 1 ? 3 : 2, app.pasos[2] === 1 ? "wabot funciona, pero no pudo conectarse a WhatsApp. ¿Hay internet?" : "wabot arrancó, pero no responde."); return }
            app.consultar()
        }
    }
    function consultar() {
        let x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200 || !reloj.running) return
            let d = null
            try { d = JSON.parse(x.responseText) } catch (e) { return }
            app.version = d.version || ""
            app.paso(1, 1); app.paso(2, 1)
            if (d.estado === "error") { app.fallo(3, d.error || "error de wabot"); return }
            if (d.hayQr === true || d.estado === "conectado") {
                app.paso(3, 1)
                app.estado = "¡Funciona! wabot " + app.version + " corre desde el plugin."
                reloj.stop()
                app.bot.detener()
            }
        }
        x.open("GET", "http://127.0.0.1:" + puerto + "/estado")
        x.send()
    }

    component Boton: Rectangle {
        id: boton
        property string texto: ""
        signal tocado()
        width: parent ? parent.width : 100
        height: app.fs * 2.6
        radius: app.fs * 0.3
        color: zona.pressed ? 'white' : 'black'
        border.color: 'white'
        border.width: 2
        Text {
            anchors.centerIn: parent
            text: boton.texto
            color: zona.pressed ? 'black' : 'white'
            font.pixelSize: app.fs
            font.bold: true
            Accessible.ignored: true
        }
        MouseArea { id: zona; anchors.fill: parent; onClicked: boton.tocado() }
        Accessible.role: Accessible.Button
        Accessible.name: texto
        Accessible.onPressAction: boton.tocado()
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: app.fs
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        Column {
            id: col
            width: parent.width
            topPadding: app.fs * 2
            spacing: app.fs * 0.8
            Text {
                width: parent.width
                text: app.estado
                color: 'white'
                font.pixelSize: app.fs * 1.2
                font.bold: true
                wrapMode: Text.Wrap
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Repeater {
                model: 4
                delegate: Text {
                    required property int index
                    readonly property int v: app.pasos[index]
                    width: col.width
                    text: (v === 1 ? "✔ " : (v === 2 ? "✖ " : "○ ")) + (index + 1) + ". " + app.titulos[index]
                    color: v === 1 ? '#80ff80' : (v === 2 ? '#ff8060' : 'white')
                    font.pixelSize: app.fs
                    font.bold: true
                    wrapMode: Text.Wrap
                    Accessible.role: Accessible.StaticText
                    Accessible.name: app.titulos[index] + (v === 1 ? ": bien" : (v === 2 ? ": falló" : ": falta"))
                }
            }
            Boton { texto: "PROBAR DE NUEVO"; onTocado: app.probar() }
            Boton { texto: "CERRAR"; onTocado: Qt.quit() }
            // lo que escribió wabot, para mandar una captura si algo falla
            Text {
                visible: text !== ""
                width: parent.width
                text: app.bot ? app.bot.registro : ""
                color: 'white'
                font.pixelSize: app.fs * 0.7
                font.bold: true
                wrapMode: Text.WrapAnywhere
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }
}
