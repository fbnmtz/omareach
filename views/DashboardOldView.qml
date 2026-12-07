import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: dashTab
  required property var root
  required property var strings

  spacing: Style.space(10)

  Rectangle {
    width: parent.width
    height: summaryRow.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    color: Qt.alpha(Commons.Color.popups.text, 0.06)
    border.width: 1
    border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

    Row {
      id: summaryRow
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Style.space(12)
      spacing: Style.space(10)

      Item {
        width: chartIcon.implicitWidth
        height: summaryTextCol.implicitHeight
        Text {
          id: chartIcon
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: "󰄨"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }
      }

      Column {
        id: summaryTextCol
        width: parent.width - chartIcon.implicitWidth - chevronText.implicitWidth - Style.space(20)
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: dashTab.strings.t("summary")
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          textFormat: Text.PlainText
          text: dashTab.root.activeCount > 0 ? String(dashTab.root.activeCount) + " / " + String(dashTab.root.services.length) : dashTab.strings.t("noActive")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Rectangle {
          width: parent.width
          height: Style.space(4)
          radius: Style.space(2)
          color: Qt.alpha(Commons.Color.popups.text, 0.10)

          Rectangle {
            width: dashTab.root.services.length > 0 ? parent.width * (dashTab.root.activeCount / dashTab.root.services.length) : 0
            height: parent.height
            radius: parent.radius
            color: Commons.Color.popups.text
            opacity: 0.85
          }
        }
      }

      Item {
        width: chevronText.implicitWidth
        height: summaryTextCol.implicitHeight
        Text {
          id: chevronText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: dashTab.root.dashboardExpanded ? "▾" : "▸"
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: dashTab.root.dashboardExpanded = !dashTab.root.dashboardExpanded
    }
  }

  Repeater {
    model: dashTab.root.services
    delegate: Rectangle {
      required property var modelData
      visible: dashTab.root.dashboardExpanded
      width: dashTab.width
      height: statCol.implicitHeight + Style.space(20)
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.08 : 0.03)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.12 : 0.06)

      property var st: dashTab.root.serviceState(modelData.id)
      property var stats: dashTab.root.serviceStats(modelData.id)
      property bool svcActive: st.active === "active"

      Column {
        id: statCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(12)
        spacing: Style.space(8)

        Row {
          width: parent.width
          spacing: Style.space(8)

          Text {
            id: svcIcon2
            textFormat: Text.PlainText
            text: modelData.icon || "󰒍"
            color: svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Column {
            width: parent.width - svcIcon2.implicitWidth - statControl.implicitWidth - Style.space(16)
            spacing: Style.space(1)

            Text {
              textFormat: Text.PlainText
              text: dashTab.strings.t(modelData.labelKey)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Row {
              width: parent.width
              spacing: Style.space(6)

              Text {
                textFormat: Text.PlainText
                text: "●"
                color: svcActive ? "#9ece6a" : Qt.alpha(Commons.Color.popups.text, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: dashTab.root.statusText(modelData)
                color: svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.65)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
                width: parent.width - Style.space(16)
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          Item {
            id: statControl
            implicitWidth: st.installed ? svcToggle.implicitWidth : installAction.implicitWidth
            implicitHeight: Math.max(svcToggle.implicitHeight, installAction.implicitHeight)

            ToggleSwitch {
              id: svcToggle
              visible: st.installed
              checked: svcActive
              trackHeight: Style.space(16)
              foreground: Commons.Color.popups.text
              onToggled: {
                dashTab.root.toggleService(modelData)
                dashTab.root.refreshLater()
              }
            }

            Button {
              id: installAction
              visible: !st.installed
              anchors.verticalCenter: parent.verticalCenter
              text: dashTab.strings.t("install")
              fontSize: Style.font.bodySmall
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              enabled: !!modelData.installCmd
              onClicked: {
                if (modelData.installCmd) dashTab.root.runDetached(modelData.installCmd)
                dashTab.root.refreshLater()
              }
            }
          }
        }

        Grid {
          width: parent.width
          columns: 2
          columnSpacing: Style.space(12)
          rowSpacing: Style.space(6)

          Column {
            width: (parent.width - Style.space(12)) / 2
            spacing: Style.space(1)
            Text { textFormat: Text.PlainText; text: dashTab.strings.t("stats.uptime"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Text {
              id: uptimeValue
              textFormat: Text.PlainText
              text: {
                if (uptimeHover.containsMouse && stats.uptimeSince && String(stats.uptimeSince).length > 0)
                  return String(stats.uptimeSince)
                if (stats.uptime && String(stats.uptime).length > 0)
                  return String(stats.uptime)
                return dashTab.strings.t("stats.none")
              }
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WrapAnywhere
              width: parent.width
              MouseArea {
                id: uptimeHover
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
              }
            }
          }

          Column {
            width: (parent.width - Style.space(12)) / 2
            spacing: Style.space(1)
            Text { textFormat: Text.PlainText; text: dashTab.strings.t("stats.active"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Text { textFormat: Text.PlainText; text: (stats.activeConnections !== undefined && String(stats.activeConnections) !== "") ? String(stats.activeConnections) : dashTab.strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; width: parent.width }
          }

          Column {
            width: (parent.width - Style.space(12)) / 2
            spacing: Style.space(1)
            Text { textFormat: Text.PlainText; text: dashTab.strings.t("stats.total"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Text { textFormat: Text.PlainText; text: (stats.totalConnections !== undefined && String(stats.totalConnections) !== "") ? String(stats.totalConnections) : dashTab.strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; width: parent.width }
          }

          Column {
            width: (parent.width - Style.space(12)) / 2
            spacing: Style.space(1)
            Text { textFormat: Text.PlainText; text: dashTab.strings.t("stats.extra"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Text { textFormat: Text.PlainText; text: (stats.extra && String(stats.extra).length > 0) ? String(stats.extra) : dashTab.strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.WrapAnywhere; width: parent.width }
          }
        }
      }
    }
  }
}
