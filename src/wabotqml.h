#ifndef WABOTQML_H
#define WABOTQML_H

#include <QObject>
#include <QProcess>
#include <QString>

// Arranca wabot (el puente con WhatsApp) desde la carpeta descargada del plugin.
//
// wabot es un programa, no una librería. Desde Android 10 no se puede ejecutar un programa
// guardado en la carpeta privada de la app, pero sí pedirle al cargador del sistema
// (/system/bin/linker64) que lo abra. Así funciona Termux.
class WabotQml : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool corriendo READ corriendo NOTIFY corriendoChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString registro READ registro NOTIFY registroChanged)

public:
    explicit WabotQml(QObject *parent = nullptr);
    ~WabotQml() override;

    bool corriendo() const { return m_corriendo; }
    QString error() const { return m_error; }
    QString registro() const { return m_registro; }   // lo último que escribió wabot

    // carpeta: plugins.carpeta("runik-wabot-plugin"). datos: carpeta privada donde wabot guarda
    // la sesión. Devuelve true si arrancó; para saber si ya atiende, preguntar a /estado.
    Q_INVOKABLE bool iniciar(const QString &carpeta, const QString &datos, int puerto = 8081);
    Q_INVOKABLE void detener();

signals:
    void corriendoChanged();
    void errorChanged();
    void registroChanged();
    void terminado(int codigo);

private:
    bool fallar(const QString &e);
    void setError(const QString &e);
    void setCorriendo(bool v);
    void leer();
    QString copiarAPrivado(const QString &origen);

    QProcess m_proceso;
    bool m_corriendo = false;
    bool m_deteniendo = false;
    QString m_error;
    QString m_registro;
};

#endif // WABOTQML_H
