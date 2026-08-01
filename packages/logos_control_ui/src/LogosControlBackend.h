#pragma once

#include <QString>

#include "logos_ui_plugin_context.h"
#include "rep_LogosControlBackend_source.h"

class LogosControlBackend final : public LogosControlBackendSimpleSource,
                                  public LogosUiPluginContext
{
public:
    LogosControlBackend() = default;

    QString refresh() override;
    QString startDelivery(QString configJson) override;
    QString stopDelivery() override;
    QString startStorage(QString configJson) override;
    QString stopStorage() override;

protected:
    void onContextReady() override;

private:
    void refreshLezState();
    void refreshDeliveryState();
    void refreshStorageState();
    QString unavailableReceipt() const;

    QString m_deliveryRawStatus;
    QString m_storageRawStatus;
};
