#include "plugin.h"
#include "wabotqml.h"
#include <qqml.h>

bool RunikWabotPlugin::registrar()
{
    return qmlRegisterType<WabotQml>("runik.Wabot", 1, 0, "Wabot") >= 0;
}
