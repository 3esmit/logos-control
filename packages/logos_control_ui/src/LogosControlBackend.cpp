#include "LogosControlBackend.h"

#include <QByteArray>
#include <QJsonDocument>
#include <QJsonObject>

#include <cstdint>

#include "logos_sdk.h"

namespace {

constexpr qsizetype kMaximumConfigBytes = 64 * 1024;

bool validJsonObject(const QString& source, QString& output)
{
    const QByteArray encoded = source.trimmed().toUtf8();
    if (encoded.isEmpty() || encoded.size() > kMaximumConfigBytes
        || encoded.contains('\0')) {
        return false;
    }

    QJsonParseError error;
    const QJsonDocument parsed = QJsonDocument::fromJson(encoded, &error);
    if (error.error != QJsonParseError::NoError || !parsed.isObject())
        return false;

    output = QString::fromUtf8(
        QJsonDocument(parsed.object()).toJson(QJsonDocument::Compact));
    return true;
}

QString stateFromStatus(const QString& status)
{
    QJsonParseError error;
    const QJsonDocument parsed = QJsonDocument::fromJson(
        status.toUtf8(), &error);
    if (error.error != QJsonParseError::NoError || !parsed.isObject())
        return {};
    return parsed.object().value(QStringLiteral("state")).toString();
}

QString conciseNodeStatus(const QString& status)
{
    QJsonParseError error;
    const QJsonDocument parsed = QJsonDocument::fromJson(
        status.toUtf8(), &error);
    if (error.error != QJsonParseError::NoError || !parsed.isObject())
        return QStringLiteral("state=unavailable;reason=status-format");

    const QJsonObject node = parsed.object();
    const QString state = node.value(QStringLiteral("state")).toString();
    if (state.isEmpty())
        return QStringLiteral("state=unavailable;reason=status-state");

    QStringList fields{QStringLiteral("state=") + state};
    const QString health = node.value(QStringLiteral("health")).toString();
    if (!health.isEmpty())
        fields.append(QStringLiteral("health=") + health);

    const QString errorMessage =
        node.value(QStringLiteral("last_error")).toString();
    if (!errorMessage.isEmpty())
        fields.append(QStringLiteral("error=") + errorMessage);

    return fields.join(QLatin1Char(';'));
}

QString rejected(const QString& action, const QString& reason)
{
    return QStringLiteral("rejected=") + action + QLatin1Char(';')
        + (reason.isEmpty() ? QStringLiteral("module-rejected") : reason);
}

QString moduleError(const QString& action, const LogosResult& result)
{
    return result.success
        ? QString{}
        : rejected(action, result.error.toString());
}

} // namespace

void LogosControlBackend::onContextReady()
{
    refresh();
}

QString LogosControlBackend::unavailableReceipt() const
{
    return QStringLiteral("rejected=control-not-ready");
}

void LogosControlBackend::refreshLezState()
{
    if (!isContextReady()) {
        setLezStatus(QStringLiteral("state=unavailable"));
        return;
    }

    logos::CallError error;
    const QString name = modules().lez_core.name(&error);
    if (!error.ok() || name.isEmpty()) {
        setLezStatus(QStringLiteral("state=unavailable;reason=module-call"));
        return;
    }

    const QString version = modules().lez_core.version(&error);
    if (!error.ok() || version.isEmpty()) {
        setLezStatus(QStringLiteral("state=unavailable;reason=version-call"));
        return;
    }

    const std::int64_t height =
        modules().lez_core.get_current_block_height(&error);
    if (!error.ok() || height < 0) {
        setLezStatus(
            QStringLiteral("state=client-available;wallet=not-open;module=")
            + name
            + QStringLiteral(";version=")
            + version);
        return;
    }

    const std::int64_t synced =
        modules().lez_core.get_last_synced_block(&error);
    if (!error.ok() || synced < 0) {
        setLezStatus(
            QStringLiteral("state=wallet-open;module=")
            + name
            + QStringLiteral(";version=")
            + version
            + QStringLiteral(";height=") + QString::number(height)
            + QStringLiteral(";synced=unavailable"));
        return;
    }

    setLezStatus(
        QStringLiteral("state=wallet-open;module=")
        + name
        + QStringLiteral(";version=") + version
        + QStringLiteral(";height=") + QString::number(height)
        + QStringLiteral(";synced=") + QString::number(synced));
}

void LogosControlBackend::refreshDeliveryState()
{
    if (!isContextReady()) {
        setDeliveryStatus(QStringLiteral("state=unavailable"));
        return;
    }

    m_deliveryRawStatus = modules().delivery_module.nodeStatus();
    setDeliveryStatus(m_deliveryRawStatus.isEmpty()
        ? QStringLiteral("state=unavailable;reason=status-call")
        : conciseNodeStatus(m_deliveryRawStatus));
}

void LogosControlBackend::refreshStorageState()
{
    if (!isContextReady()) {
        setStorageStatus(QStringLiteral("state=unavailable"));
        return;
    }

    m_storageRawStatus = modules().storage_module.nodeStatus();
    setStorageStatus(m_storageRawStatus.isEmpty()
        ? QStringLiteral("state=unavailable;reason=status-call")
        : conciseNodeStatus(m_storageRawStatus));
}

QString LogosControlBackend::refresh()
{
    if (!isContextReady())
        return unavailableReceipt();

    refreshLezState();
    refreshDeliveryState();
    refreshStorageState();
    return QStringLiteral("ok;control=refreshed");
}

QString LogosControlBackend::startDelivery(QString configJson)
{
    if (!isContextReady())
        return unavailableReceipt();

    refreshDeliveryState();
    const QString state = stateFromStatus(m_deliveryRawStatus);
    if (state == QStringLiteral("running")
        || state == QStringLiteral("starting")) {
        return QStringLiteral("ok;delivery=already-active;state=") + state;
    }
    if (state.isEmpty() || state == QStringLiteral("unavailable")) {
        return rejected(QStringLiteral("delivery-status"),
                        QStringLiteral("unavailable"));
    }
    if (state == QStringLiteral("uninitialized")) {
        QString config;
        if (!validJsonObject(configJson, config)) {
            return rejected(QStringLiteral("delivery-config"),
                            QStringLiteral("invalid-json-object"));
        }
        const LogosResult created =
            modules().delivery_module.createNode(config);
        const QString creationError = moduleError(
            QStringLiteral("delivery-create"), created);
        if (!creationError.isEmpty()) {
            refreshDeliveryState();
            return creationError;
        }
    } else if (state != QStringLiteral("stopped")) {
        return rejected(QStringLiteral("delivery-start"),
                        QStringLiteral("state-") + state);
    }

    const LogosResult started = modules().delivery_module.start();
    const QString startError = moduleError(
        QStringLiteral("delivery-start"), started);
    refreshDeliveryState();
    if (!startError.isEmpty())
        return startError;
    return QStringLiteral("ok;delivery=start-requested;status=")
        + deliveryStatus();
}

QString LogosControlBackend::stopDelivery()
{
    if (!isContextReady())
        return unavailableReceipt();

    refreshDeliveryState();
    if (stateFromStatus(m_deliveryRawStatus) != QStringLiteral("running")) {
        return rejected(QStringLiteral("delivery-stop"),
                        QStringLiteral("state-")
                        + stateFromStatus(m_deliveryRawStatus));
    }

    const LogosResult stopped = modules().delivery_module.stop();
    const QString stopError = moduleError(
        QStringLiteral("delivery-stop"), stopped);
    refreshDeliveryState();
    if (!stopError.isEmpty())
        return stopError;
    return QStringLiteral("ok;delivery=stop-requested;status=")
        + deliveryStatus();
}

QString LogosControlBackend::startStorage(QString configJson)
{
    if (!isContextReady())
        return unavailableReceipt();

    refreshStorageState();
    const QString state = stateFromStatus(m_storageRawStatus);
    if (state == QStringLiteral("running")
        || state == QStringLiteral("starting")) {
        return QStringLiteral("ok;storage=already-active;state=") + state;
    }
    if (state.isEmpty() || state == QStringLiteral("unavailable")) {
        return rejected(QStringLiteral("storage-status"),
                        QStringLiteral("unavailable"));
    }
    if (state == QStringLiteral("not_initialized")
        || state == QStringLiteral("uninitialized")) {
        QString config;
        if (!validJsonObject(configJson, config)) {
            return rejected(QStringLiteral("storage-config"),
                            QStringLiteral("invalid-json-object"));
        }
        if (!modules().storage_module.init(config)) {
            refreshStorageState();
            return rejected(QStringLiteral("storage-create"),
                            QStringLiteral("module-rejected"));
        }
    } else if (state != QStringLiteral("stopped")) {
        return rejected(QStringLiteral("storage-start"),
                        QStringLiteral("state-") + state);
    }

    if (!modules().storage_module.start()) {
        refreshStorageState();
        return rejected(QStringLiteral("storage-start"),
                        QStringLiteral("module-rejected"));
    }
    refreshStorageState();
    return QStringLiteral("ok;storage=start-requested;status=")
        + storageStatus();
}

QString LogosControlBackend::stopStorage()
{
    if (!isContextReady())
        return unavailableReceipt();

    refreshStorageState();
    if (stateFromStatus(m_storageRawStatus) != QStringLiteral("running")) {
        return rejected(QStringLiteral("storage-stop"),
                        QStringLiteral("state-")
                        + stateFromStatus(m_storageRawStatus));
    }

    const LogosResult stopped = modules().storage_module.stop();
    const QString stopError = moduleError(
        QStringLiteral("storage-stop"), stopped);
    refreshStorageState();
    if (!stopError.isEmpty())
        return stopError;
    return QStringLiteral("ok;storage=stop-requested;status=")
        + storageStatus();
}
