#include "wabotqml.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QOperatingSystemVersion>
#include <QStandardPaths>
#include <QStringList>
#include <QUrl>

#if defined(__aarch64__)
static const char kAbi[] = "arm64-v8a";
static const char kCargador[] = "/system/bin/linker64";
#elif defined(__arm__)
static const char kAbi[] = "armeabi-v7a";
static const char kCargador[] = "/system/bin/linker";
#else
static const char kAbi[] = "linux-x86_64";
static const char kCargador[] = "";
#endif

WabotQml::WabotQml(QObject *parent)
    : QObject(parent)
{
    m_proceso.setProcessChannelMode(QProcess::MergedChannels);
    connect(&m_proceso, &QProcess::readyReadStandardOutput, this, &WabotQml::leer);
    connect(&m_proceso, &QProcess::finished, this, [this](int codigo, QProcess::ExitStatus) {
        leer();
        setCorriendo(false);
        if (!m_deteniendo)
            setError(QStringLiteral("wabot se cerró (código %1)").arg(codigo));
        emit terminado(codigo);
    });
}

WabotQml::~WabotQml()
{
    m_proceso.disconnect(this);
    detener();
}

void WabotQml::setError(const QString &e)
{
    if (!e.isEmpty())
        qWarning() << "Wabot:" << e;
    if (e == m_error)
        return;
    m_error = e;
    emit errorChanged();
}

bool WabotQml::fallar(const QString &e)
{
    setError(e);
    return false;
}

void WabotQml::setCorriendo(bool v)
{
    if (v == m_corriendo)
        return;
    m_corriendo = v;
    emit corriendoChanged();
}

void WabotQml::leer()
{
    const QByteArray t = m_proceso.readAllStandardOutput();
    if (t.isEmpty())
        return;
    qInfo().noquote() << "wabot:" << QString::fromUtf8(t).trimmed();
    m_registro = (m_registro + QString::fromUtf8(t)).right(4000);
    emit registroChanged();
}

// Los programas descargados están en Documents, y de ahí Android no deja abrirlos: se copia a la
// carpeta privada, con la huella en el nombre. Así, un wabot nuevo se usa sin reiniciar Runik.
QString WabotQml::copiarAPrivado(const QString &origen)
{
    QFile f(origen);
    if (!f.open(QIODevice::ReadOnly)) {
        fallar(QStringLiteral("No se pudo leer ") + origen);
        return QString();
    }
    const QByteArray datos = f.readAll();
    const QString huella = QString::fromLatin1(
        QCryptographicHash::hash(datos, QCryptographicHash::Sha256).toHex().left(16));

    QDir dir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
             + QStringLiteral("/plugins/runik-wabot-bin"));
    if (!dir.mkpath(QStringLiteral("."))) {
        fallar(QStringLiteral("No se pudo crear ") + dir.path());
        return QString();
    }
    const QString nombre = QStringLiteral("wabot-") + huella;
    const QString destino = dir.filePath(nombre);
    if (QFileInfo(destino).size() != datos.size()) {
        QFile::remove(destino);
        // Primero con otro nombre, para que nadie vea una copia a medias
        const QString temporal = destino + QStringLiteral(".%1.tmp").arg(QCoreApplication::applicationPid());
        QFile::remove(temporal);
        QFile t(temporal);
        bool ok = t.open(QIODevice::WriteOnly) && t.write(datos) == datos.size();
        t.close();
        ok = ok && t.error() == QFileDevice::NoError;
        ok = ok && t.setPermissions(QFileDevice::ReadOwner | QFileDevice::ExeOwner);
        if (ok && !QFile::rename(temporal, destino))
            ok = QFile::exists(destino);   // la copió otra instancia de Runik
        QFile::remove(temporal);
        if (!ok) {
            fallar(QStringLiteral("No se pudo copiar wabot. Puede faltar espacio en el teléfono"));
            return QString();
        }
    }
    // Versiones anteriores
    const QStringList viejos = dir.entryList({QStringLiteral("wabot-*")}, QDir::Files);
    for (const QString &v : viejos) {
        if (v != nombre && !v.endsWith(QLatin1String(".tmp")))
            dir.remove(v);
    }
    return destino;
}

bool WabotQml::iniciar(const QString &carpeta, const QString &datos, int puerto)
{
    if (m_proceso.state() != QProcess::NotRunning)
        return true;
    setError(QString());
    m_registro.clear();
    emit registroChanged();

    const QString raiz = carpeta.startsWith(QLatin1String("file:")) ? QUrl(carpeta).toLocalFile() : carpeta;
    const QString origen = raiz + QStringLiteral("/bin/") + QLatin1String(kAbi) + QStringLiteral("/wabot");
    if (!QFile::exists(origen))
        return fallar(QStringLiteral("Falta wabot para este equipo (") + QLatin1String(kAbi) + QLatin1Char(')'));
    const QString programa = copiarAPrivado(origen);
    if (programa.isEmpty())
        return false;

    QStringList args{QStringLiteral("-datos"), datos, QStringLiteral("-puerto"), QString::number(puerto)};
    QString ejecutar = programa;
#ifdef Q_OS_ANDROID
    // Antes de Android 10 se puede ejecutar directo (y el cargador no sabe abrir programas)
    if (QOperatingSystemVersion::current().majorVersion() >= 10) {
        args.prepend(programa);
        ejecutar = QLatin1String(kCargador);
    }
#endif
    m_deteniendo = false;
    m_proceso.start(ejecutar, args);
    if (!m_proceso.waitForStarted(5000))
        return fallar(QStringLiteral("Android no dejó arrancar wabot: ") + m_proceso.errorString());
    setCorriendo(true);
    return true;
}

void WabotQml::detener()
{
    if (m_proceso.state() == QProcess::NotRunning)
        return;
    m_deteniendo = true;
    m_proceso.terminate();
    if (!m_proceso.waitForFinished(1500)) {
        m_proceso.kill();
        m_proceso.waitForFinished(1500);
    }
}
