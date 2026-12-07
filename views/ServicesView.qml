import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: servicesTab
  required property var root
  required property var strings

  property string filterMode: "all" // "all" | "active" | "inactive" | "autostart"
  spacing: Style.space(10)

  function matchesFilter(svc) {
    var st = servicesTab.root.serviceState(svc.id)
    if (filterMode === "active") return st.active === "active"
    if (filterMode === "inactive") return st.active !== "active"
    if (filterMode === "autostart") return st.enabled === "enabled"
    return true
  }

  function countBy(mode) {
    var list = servicesTab.root.services || []
    if (mode === "all") return list.length
    var c = 0
    for (var i = 0; i < list.length; i++) {
      var st = servicesTab.root.serviceState(list[i].id)
      if (mode === "active" && st.active === "active") c++
      else if (mode === "inactive" && st.active !== "active") c++
      else if (mode === "autostart" && st.enabled === "enabled") c++
    }
    return c
  }

  // Filter & live readiness bar
  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: [
        { id: "all", label: servicesTab.strings.t("services.filterAll") },
        { id: "active", label: servicesTab.strings.t("services.filterActive") },
        { id: "inactive", label: servicesTab.strings.t("services.filterInactive") },
        { id: "autostart", label: servicesTab.strings.t("services.filterAutostart") }
      ]
      delegate: Button {
        required property var modelData
        text: modelData.label + " (" + servicesTab.countBy(modelData.id) + ")"
        fontSize: Style.font.bodySmall
        foreground: Commons.Color.popups.text
        fontFamily: Style.font.family
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        active: servicesTab.filterMode === modelData.id
        onClicked: servicesTab.filterMode = modelData.id
      }
    }

    Item { Layout.fillWidth: true }

    Text {
      textFormat: Text.PlainText
      text: "● " + servicesTab.countBy("active") + "/" + servicesTab.countBy("all") + " " + servicesTab.strings.t("active")
      color: servicesTab.countBy("active") > 0 ? "#9ece6a" : Qt.alpha(Commons.Color.popups.text, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      Layout.alignment: Qt.AlignVCenter
    }
  }

  Flickable {
    id: servicesFlick
    width: parent.width
    height: Math.min(servicesListCol.implicitHeight, Style.space(480))
    contentWidth: width
    contentHeight: servicesListCol.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: servicesListCol
      width: servicesFlick.width
      spacing: Style.space(10)

      Repeater {
        model: servicesTab.root.services
        delegate: Rectangle {
          id: card
          required property var modelData

          readonly property var st: servicesTab.root.serviceState(modelData.id)
          readonly property bool installed: st.installed
          readonly property bool svcActive: st.active === "active"
          readonly property bool svcEnabled: st.enabled === "enabled"

          visible: servicesTab.matchesFilter(modelData)
          width: servicesListCol.width
      height: visible ? (cardCol.implicitHeight + Style.space(20)) : 0
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, cardMouse.containsMouse ? (svcActive ? 0.10 : 0.06) : (svcActive ? 0.07 : 0.03))
      border.width: 1
      border.color: svcActive
        ? Qt.alpha("#9ece6a", 0.35)
        : Qt.alpha(Commons.Color.popups.text, cardMouse.containsMouse ? 0.16 : 0.08)

      Behavior on color { ColorAnimation { duration: 120 } }
      Behavior on border.color { ColorAnimation { duration: 120 } }

      MouseArea {
        id: cardMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
      }

      // Left accent bar
      Rectangle {
        width: Style.space(3)
        height: parent.height - Style.space(16)
        anchors.left: parent.left
        anchors.leftMargin: Style.space(4)
        anchors.verticalCenter: parent.verticalCenter
        radius: Style.space(2)
        color: !card.installed ? Qt.alpha(Commons.Color.popups.text, 0.15) : (card.svcActive ? "#9ece6a" : "#7aa2f7")
        opacity: card.svcActive ? 0.9 : 0.45
      }

      Column {
        id: cardCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Style.space(16)
        anchors.rightMargin: Style.space(12)
        spacing: Style.space(8)

        // Header row: icon badge + title/unit/status + power toggle/install
        RowLayout {
          width: parent.width
          spacing: Style.space(10)

          Rectangle {
            width: Style.space(34)
            height: Style.space(34)
            radius: Style.cornerRadius
            color: !card.installed
              ? Qt.alpha(Commons.Color.popups.text, 0.06)
              : (card.svcActive ? Qt.alpha("#9ece6a", 0.16) : Qt.alpha("#7aa2f7", 0.12))
            border.width: 1
            border.color: !card.installed
              ? Qt.alpha(Commons.Color.popups.text, 0.08)
              : (card.svcActive ? Qt.alpha("#9ece6a", 0.35) : Qt.alpha("#7aa2f7", 0.25))

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: card.modelData.icon || "󰒍"
              color: !card.installed ? Qt.alpha(Commons.Color.popups.text, 0.4) : (card.svcActive ? "#9ece6a" : "#7aa2f7")
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
            }
          }

          Column {
            Layout.fillWidth: true
            spacing: Style.space(2)

            RowLayout {
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: servicesTab.strings.t(card.modelData.labelKey)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
                Layout.preferredWidth: Style.space(126)
                Layout.minimumWidth: Style.space(126)
                elide: Text.ElideRight
              }

              Rectangle {
                radius: Style.space(4)
                color: !card.installed
                  ? Qt.alpha("#ff6b6b", 0.14)
                  : (card.svcActive ? Qt.alpha("#9ece6a", 0.16) : Qt.alpha(Commons.Color.popups.text, 0.08))
                Layout.preferredWidth: Style.space(88)
                Layout.minimumWidth: Style.space(88)
                implicitHeight: statusPillTxt.implicitHeight + Style.space(4)

                Text {
                  id: statusPillTxt
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: !card.installed
                    ? servicesTab.strings.t("notInstalled")
                    : (card.svcActive ? servicesTab.strings.t("active") : servicesTab.strings.t("inactive"))
                  color: !card.installed ? "#ff6b6b" : (card.svcActive ? "#9ece6a" : Qt.alpha(Commons.Color.popups.text, 0.7))
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }

              Rectangle {
                visible: card.installed && card.svcEnabled
                radius: Style.space(4)
                color: Qt.alpha("#7aa2f7", 0.14)
                Layout.preferredWidth: Style.space(78)
                Layout.minimumWidth: Style.space(78)
                implicitHeight: autoPillTxt.implicitHeight + Style.space(4)

                Text {
                  id: autoPillTxt
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: servicesTab.strings.t("autostart")
                  color: "#7aa2f7"
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }

              Item { Layout.fillWidth: true }
            }

            Text {
              textFormat: Text.PlainText
              text: card.modelData.noteKey !== ""
                ? (card.modelData.unit + " · " + servicesTab.strings.t(card.modelData.noteKey))
                : card.modelData.unit
              color: Qt.alpha(Commons.Color.popups.text, 0.55)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Row {
            spacing: Style.space(8)
            Layout.alignment: Qt.AlignVCenter

            ToggleSwitch {
              visible: card.installed
              checked: card.svcActive
              trackHeight: Style.space(18)
              foreground: Commons.Color.popups.text
              anchors.verticalCenter: parent.verticalCenter
              onToggled: {
                servicesTab.root.toggleService(card.modelData)
                servicesTab.root.refreshLater()
              }
            }

            Button {
              visible: !card.installed
              text: servicesTab.strings.t("install")
              iconText: "󰇚"
              fontSize: Style.font.bodySmall
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              enabled: !!card.modelData.installCmd
              onClicked: {
                if (card.modelData.installCmd) servicesTab.root.runDetached(card.modelData.installCmd)
                servicesTab.root.refreshLater()
              }
            }
          }
        }

        // Bottom controls row: Autostart pill + action buttons
        RowLayout {
          width: parent.width
          spacing: Style.space(8)
          visible: card.installed || !!card.modelData.setupCmd || !!card.modelData.removeCmd

          Rectangle {
            visible: card.installed && card.modelData.kind !== "ssh-session"
            radius: Style.cornerRadius
            color: Qt.alpha(Commons.Color.popups.text, 0.04)
            border.width: 1
            border.color: Qt.alpha(Commons.Color.popups.text, 0.08)
            implicitWidth: autoRow.implicitWidth + Style.space(14)
            implicitHeight: autoRow.implicitHeight + Style.space(8)

            Row {
              id: autoRow
              anchors.centerIn: parent
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: servicesTab.strings.t("autostart")
                color: Qt.alpha(Commons.Color.popups.text, 0.78)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                anchors.verticalCenter: parent.verticalCenter
              }

              ToggleSwitch {
                checked: card.svcEnabled
                trackHeight: Style.space(14)
                foreground: Commons.Color.popups.text
                anchors.verticalCenter: parent.verticalCenter
                onToggled: {
                  servicesTab.root.toggleAutostart(card.modelData)
                  servicesTab.root.refreshLater()
                }
              }
            }
          }

          Item { Layout.fillWidth: true }

          Row {
            spacing: Style.space(6)

            Button {
              visible: !!card.modelData.setupCmd
              text: servicesTab.strings.t("setup")
              iconText: "󰒓"
              fontSize: Style.font.bodySmall
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              onClicked: servicesTab.root.runDetached(card.modelData.setupCmd)
            }

            Button {
              visible: !!card.modelData.openCmd && card.installed
              text: servicesTab.strings.t("open")
              iconText: "󰏌"
              fontSize: Style.font.bodySmall
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              onClicked: servicesTab.root.runDetached(card.modelData.openCmd)
            }

            Button {
              visible: !!card.modelData.removeCmd && card.installed
              text: servicesTab.strings.t("remove")
              iconText: "󰆴"
              fontSize: Style.font.bodySmall
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              onClicked: servicesTab.root.runDetached(card.modelData.removeCmd)
            }
          }
        }
      }
    }
      }
    }
  }
}
