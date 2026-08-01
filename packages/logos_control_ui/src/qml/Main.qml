pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "logosControlRoot"

    readonly property var backend: logos.module("logos_control_ui")
    readonly property string lezStatus: backend ? backend.lezStatus : "state=unavailable"
    readonly property string deliveryStatus: backend ? backend.deliveryStatus : "state=unavailable"
    readonly property string storageStatus: backend ? backend.storageStatus : "state=unavailable"
    property bool ready: false
    property string actionResult: ""

    function statusValue(status, name) {
        const prefix = name + "="
        const fields = status.split(";")
        for (let index = 0; index < fields.length; index += 1) {
            if (fields[index].startsWith(prefix))
                return fields[index].slice(prefix.length)
        }
        return ""
    }

    function titleCase(value) {
        const words = value.replace(/_/g, " ")
        return words.length > 0
            ? words.charAt(0).toUpperCase() + words.slice(1)
            : words
    }

    function nodeSummary(status) {
        const state = statusValue(status, "state")
        const health = statusValue(status, "health")
        const reason = statusValue(status, "reason")
        let summary = state.length > 0 ? titleCase(state) : "Unavailable"
        if (health.length > 0 && health !== "unknown")
            summary += " · health " + titleCase(health)
        if (reason.length > 0)
            summary += " · " + titleCase(reason)
        return summary
    }

    function canStart(status, config) {
        const state = statusValue(status, "state")
        return state === "stopped" || ((state === "uninitialized" || state === "not_initialized")
            && config.trim().length > 0)
    }

    function canStop(status) {
        return statusValue(status, "state") === "running"
    }

    function invoke(call, afterSuccess) {
        if (!ready || !backend) {
            actionResult = "Control module is still loading."
            return
        }
        logos.watch(call, function(value) {
            actionResult = String(value)
            if (actionResult.startsWith("ok;") && afterSuccess)
                afterSuccess()
            backend.refresh()
        }, function(error) {
            actionResult = "Request failed: " + String(error)
            backend.refresh()
        })
    }

    Connections {
        target: logos
        function onViewModuleReadyChanged(moduleName, isReady) {
            if (moduleName === "logos_control_ui")
                root.ready = isReady && root.backend !== null
        }
    }

    Component.onCompleted: {
        root.ready = root.backend !== null && logos.isViewModuleReady("logos_control_ui")
        if (root.ready)
            root.backend.refresh()
    }

    Timer {
        interval: 1500
        repeat: true
        running: root.ready
        onTriggered: root.backend.refresh()
    }

    Rectangle {
        anchors.fill: parent
        color: "#20242b"

        Flickable {
            id: scrollArea
            anchors.fill: parent
            anchors.margins: 20
            clip: true
            contentWidth: width
            contentHeight: content.implicitHeight

            ScrollBar.vertical: ScrollBar {}

            ColumnLayout {
                id: content
                width: scrollArea.width
                spacing: 14

                // Basecamp's tab strip overlaps the top edge of an embedded
                // QML view. Keep the page title in the visible content area.
                Item { Layout.preferredHeight: 42 }

                Label {
                    text: "Logos Control"
                    color: "#f3f5f7"
                    font.pixelSize: 28
                    font.bold: true
                    Layout.fillWidth: true
                }

                Label {
                    text: "Start and stop local Delivery and Storage nodes. Palace rooms are managed separately."
                    color: "#bdc7d5"
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    color: root.actionResult.startsWith("ok;") ? "#173d2b" : "#472d31"
                    border.color: root.actionResult.startsWith("ok;") ? "#377b57" : "#93616a"
                    radius: 6
                    visible: root.actionResult.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: resultText.implicitHeight + 20

                    Label {
                        id: resultText
                        anchors.fill: parent
                        anchors.margins: 10
                        text: root.actionResult.replace(/;/g, " · ")
                        color: "#f3f5f7"
                        wrapMode: Text.WrapAnywhere
                        Accessible.name: "Latest control result"
                    }
                }

                Rectangle {
                    color: "#171c22"
                    border.color: "#4d5b6b"
                    radius: 8
                    Layout.fillWidth: true
                    Layout.preferredHeight: lezContent.implicitHeight + 28

                    ColumnLayout {
                        id: lezContent
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Label {
                            text: "LEZ wallet client"
                            color: "#f3f5f7"
                            font.pixelSize: 18
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Label {
                            objectName: "lezStatus"
                            readonly property string state: root.statusValue(root.lezStatus, "state")
                            text: state === "wallet-open"
                                ? "Wallet open"
                                : state === "client-available"
                                    ? "Wallet client available"
                                    : "Wallet client unavailable"
                            color: state === "wallet-open" || state === "client-available"
                                ? "#8ad6a2" : "#f1b5b5"
                            Layout.fillWidth: true
                        }

                        Label {
                            text: "Use a wallet client to create or open a wallet. This screen only reports its availability."
                            color: "#bdc7d5"
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Button {
                                objectName: "refreshLez"
                                text: "Refresh"
                                enabled: root.ready
                                onClicked: root.backend.refresh()
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                Rectangle {
                    color: "#171c22"
                    border.color: "#4d5b6b"
                    radius: 8
                    Layout.fillWidth: true
                    Layout.preferredHeight: deliveryContent.implicitHeight + 28

                    ColumnLayout {
                        id: deliveryContent
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Label {
                            text: "Delivery node"
                            color: "#f3f5f7"
                            font.pixelSize: 18
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Label {
                            objectName: "deliveryStatus"
                            text: "Status: " + root.nodeSummary(root.deliveryStatus)
                            color: root.statusValue(root.deliveryStatus, "state") === "running"
                                ? "#8ad6a2" : "#bdc7d5"
                            Layout.fillWidth: true
                        }

                        Label {
                            text: "Paste configuration JSON for the first start. A stopped node can start again without re-entering it."
                            color: "#bdc7d5"
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        TextArea {
                            id: deliveryConfig
                            objectName: "deliveryConfig"
                            placeholderText: "Delivery node configuration JSON"
                            placeholderTextColor: "#8795a8"
                            color: "#f3f5f7"
                            wrapMode: TextArea.WrapAnywhere
                            selectByMouse: true
                            Accessible.name: placeholderText
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92

                            background: Rectangle {
                                color: "#101419"
                                border.color: "#4d5b6b"
                                radius: 5
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Button {
                                objectName: "startDelivery"
                                text: "Start"
                                enabled: root.ready && root.canStart(root.deliveryStatus, deliveryConfig.text)
                                onClicked: root.invoke(
                                    root.backend.startDelivery(deliveryConfig.text.trim()),
                                    function() { deliveryConfig.clear() })
                            }

                            Button {
                                objectName: "stopDelivery"
                                text: "Stop"
                                enabled: root.ready && root.canStop(root.deliveryStatus)
                                onClicked: root.invoke(root.backend.stopDelivery())
                            }

                            Button {
                                objectName: "refreshDelivery"
                                text: "Refresh"
                                enabled: root.ready
                                onClicked: root.backend.refresh()
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                Rectangle {
                    color: "#171c22"
                    border.color: "#4d5b6b"
                    radius: 8
                    Layout.fillWidth: true
                    Layout.preferredHeight: storageContent.implicitHeight + 28

                    ColumnLayout {
                        id: storageContent
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Label {
                            text: "Storage node"
                            color: "#f3f5f7"
                            font.pixelSize: 18
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Label {
                            objectName: "storageStatus"
                            text: "Status: " + root.nodeSummary(root.storageStatus)
                            color: root.statusValue(root.storageStatus, "state") === "running"
                                ? "#8ad6a2" : "#bdc7d5"
                            Layout.fillWidth: true
                        }

                        Label {
                            text: "Paste configuration JSON for the first start. A stopped node can start again without re-entering it."
                            color: "#bdc7d5"
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        TextArea {
                            id: storageConfig
                            objectName: "storageConfig"
                            placeholderText: "Storage node configuration JSON"
                            placeholderTextColor: "#8795a8"
                            color: "#f3f5f7"
                            wrapMode: TextArea.WrapAnywhere
                            selectByMouse: true
                            Accessible.name: placeholderText
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92

                            background: Rectangle {
                                color: "#101419"
                                border.color: "#4d5b6b"
                                radius: 5
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Button {
                                objectName: "startStorage"
                                text: "Start"
                                enabled: root.ready && root.canStart(root.storageStatus, storageConfig.text)
                                onClicked: root.invoke(
                                    root.backend.startStorage(storageConfig.text.trim()),
                                    function() { storageConfig.clear() })
                            }

                            Button {
                                objectName: "stopStorage"
                                text: "Stop"
                                enabled: root.ready && root.canStop(root.storageStatus)
                                onClicked: root.invoke(root.backend.stopStorage())
                            }

                            Button {
                                objectName: "refreshStorage"
                                text: "Refresh"
                                enabled: root.ready
                                onClicked: root.backend.refresh()
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                Item { Layout.preferredHeight: 8 }
            }
        }
    }
}
