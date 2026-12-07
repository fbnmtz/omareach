import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: logsTab
  required property var root
  required property var strings

  property string searchQuery: ""
  property int copiedLineIndex: -1
  spacing: Style.space(8)

  readonly property var displayLines: {
    var base = logsTab.root.visibleLogLines || []
    var q = String(logsTab.searchQuery || "").trim().toLowerCase()
    if (q.length === 0) return base
    var out = []
    for (var i = 0; i < base.length; i++) {
      if (String(base[i]).toLowerCase().indexOf(q) !== -1) out.push(base[i])
    }
    return out
  }

  function countForFilter(filterId) {
    var all = logsTab.root.logLines || []
    if (filterId === "all") return all.length
    var c = 0
    for (var i = 0; i < all.length; i++) {
      var line = all[i]
      if (filterId === "login") {
        if (logsTab.root.isLoginLine(line)) c++
      } else if (logsTab.root.logLevel(line) === filterId) {
        c++
      }
    }
    return c
  }

  function copySingleLine(idx, text) {
    Quickshell.execDetached(["wl-copy", String(text)])
    logsTab.copiedLineIndex = idx
    lineCopiedTimer.restart()
  }

  Timer {
    id: lineCopiedTimer
    interval: 1200
    repeat: false
    onTriggered: logsTab.copiedLineIndex = -1
  }

  // Header & action buttons
  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    PanelSectionHeader {
      text: logsTab.strings.t("logs.section")
      foreground: Commons.Color.popups.text
      fontFamily: Style.font.family
      Layout.alignment: Qt.AlignVCenter
    }

    Item { Layout.fillWidth: true }

    Button {
      text: logsTab.root.logCopied ? logsTab.strings.t("logs.copied") : logsTab.strings.t("logs.copy")
      iconText: logsTab.root.logCopied ? "󰄬" : "󰆏"
      fontSize: Style.font.bodySmall
      foreground: Commons.Color.popups.text
      fontFamily: Style.font.family
      horizontalPadding: Style.spacing.controlPaddingX
      verticalPadding: Style.spacing.controlPaddingY
      bordered: true
      active: logsTab.root.logCopied
      enabled: !logsTab.root.logLoading && logsTab.displayLines.length > 0
      onClicked: {
        logsTab.root.copyLogs(logsTab.displayLines)
        lineCopiedTimer.stop()
        logsTab.copiedLineIndex = -1
      }
    }

    Button {
      text: logsTab.strings.t("refresh")
      iconText: "󰑐"
      fontSize: Style.font.bodySmall
      foreground: Commons.Color.popups.text
      fontFamily: Style.font.family
      horizontalPadding: Style.spacing.controlPaddingX
      verticalPadding: Style.spacing.controlPaddingY
      bordered: true
      onClicked: logsTab.root.refreshLogs()
    }

    Button {
      text: logsTab.strings.t("logs.openFull")
      iconText: "󰈙"
      fontSize: Style.font.bodySmall
      foreground: Commons.Color.popups.text
      fontFamily: Style.font.family
      horizontalPadding: Style.spacing.controlPaddingX
      verticalPadding: Style.spacing.controlPaddingY
      bordered: true
      onClicked: logsTab.root.openFullLog()
    }
  }

  // Service selector subtabs (single line)
  RowLayout {
    id: svcSelectorRow
    width: parent.width
    spacing: Style.space(5)

    Repeater {
      model: logsTab.root.services
      delegate: Button {
        required property var modelData
        Layout.fillWidth: true
        text: logsTab.strings.t(modelData.labelKey)
        fontSize: Style.font.bodySmall
        foreground: Commons.Color.popups.text
        fontFamily: Style.font.family
        horizontalPadding: Style.space(6)
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        active: logsTab.root.logServiceId === modelData.id
        onClicked: logsTab.root.logServiceId = modelData.id
      }
    }
  }

  // Severity & login filter pills with live counts
  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: [
        { id: "all", label: logsTab.strings.t("logs.filterAll") },
        { id: "error", label: logsTab.strings.t("logs.filterErrors") },
        { id: "warn", label: logsTab.strings.t("logs.filterWarnings") },
        { id: "login", label: logsTab.strings.t("logs.filterLogins") }
      ]
      delegate: Button {
        required property var modelData
        text: modelData.label + " (" + logsTab.countForFilter(modelData.id) + ")"
        fontSize: Style.font.bodySmall
        foreground: Commons.Color.popups.text
        fontFamily: Style.font.family
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        active: logsTab.root.logFilter === modelData.id
        onClicked: logsTab.root.logFilter = modelData.id
      }
    }

    Item { Layout.fillWidth: true }

    Text {
      textFormat: Text.PlainText
      text: logsTab.copiedLineIndex >= 0
        ? ("✓ " + logsTab.strings.t("logs.lineCopied"))
        : (logsTab.root.logLoading ? "" : (String(logsTab.displayLines.length) + " " + logsTab.strings.t("logs.lines")))
      color: logsTab.copiedLineIndex >= 0 ? "#9ece6a" : Qt.alpha(Commons.Color.popups.text, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      Layout.alignment: Qt.AlignVCenter
    }
  }

  // Live keyword search bar
  Rectangle {
    width: parent.width
    height: Style.space(32)
    radius: Style.cornerRadius
    color: Qt.alpha(Commons.Color.popups.text, searchInput.activeFocus ? 0.08 : 0.04)
    border.width: 1
    border.color: searchInput.activeFocus
      ? Qt.alpha("#7aa2f7", 0.55)
      : Qt.alpha(Commons.Color.popups.text, 0.10)

    Behavior on border.color { ColorAnimation { duration: 120 } }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(8)
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: "󰍉"
        color: searchInput.activeFocus ? "#7aa2f7" : Qt.alpha(Commons.Color.popups.text, 0.5)
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        Layout.alignment: Qt.AlignVCenter
      }

      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Text {
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.right: parent.right
          visible: logsTab.searchQuery.length === 0
          textFormat: Text.PlainText
          text: logsTab.strings.t("logs.search")
          color: Qt.alpha(Commons.Color.popups.text, 0.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        TextInput {
          id: searchInput
          anchors.fill: parent
          verticalAlignment: TextInput.AlignVCenter
          color: Commons.Color.popups.text
          selectionColor: Qt.alpha("#7aa2f7", 0.35)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          clip: true
          onTextChanged: logsTab.searchQuery = text
        }
      }

      Text {
        visible: logsTab.searchQuery.length > 0
        textFormat: Text.PlainText
        text: "✕"
        color: clearSearchMouse.containsMouse ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        Layout.alignment: Qt.AlignVCenter

        MouseArea {
          id: clearSearchMouse
          anchors.fill: parent
          anchors.margins: -Style.space(4)
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            searchInput.text = ""
            logsTab.searchQuery = ""
          }
        }
      }
    }
  }

  // Interactive log viewport
  Rectangle {
    width: parent.width
    height: Style.space(285)
    radius: Style.cornerRadius
    color: Qt.alpha(Commons.Color.popups.text, 0.03)
    border.width: 1
    border.color: Qt.alpha(Commons.Color.popups.text, 0.08)
    clip: true

    Flickable {
      id: logFlick
      anchors.fill: parent
      anchors.margins: Style.space(6)
      contentWidth: width
      contentHeight: logContent.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: logContent
        width: logFlick.width
        spacing: Style.space(2)
        onImplicitHeightChanged: {
          logFlick.contentY = Math.max(0, implicitHeight - logFlick.height)
        }

        Text {
          visible: logsTab.root.logLoading || logsTab.displayLines.length === 0
          textFormat: Text.PlainText
          text: logsTab.root.logLoading ? logsTab.strings.t("logs.loading") : logsTab.strings.t("logs.empty")
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WrapAnywhere
          width: parent.width
          padding: Style.space(6)
        }

        Repeater {
          model: logsTab.root.logLoading ? [] : logsTab.displayLines
          delegate: Rectangle {
            id: lineRow
            required property var modelData
            required property int index

            readonly property string lineStr: String(modelData)
            readonly property string lineColor: logsTab.root.logLineColor(lineStr)
            readonly property bool isCopied: logsTab.copiedLineIndex === index

            width: logContent.width
            height: lineTxt.implicitHeight + Style.space(6)
            radius: Style.space(4)
            color: isCopied
              ? Qt.alpha("#9ece6a", 0.14)
              : (lineMouse.containsMouse
                  ? Qt.alpha(Commons.Color.popups.text, 0.08)
                  : (index % 2 === 1 ? Qt.alpha(Commons.Color.popups.text, 0.025) : "transparent"))

            Rectangle {
              width: Style.space(2)
              height: parent.height - Style.space(6)
              anchors.left: parent.left
              anchors.leftMargin: Style.space(3)
              anchors.verticalCenter: parent.verticalCenter
              radius: Style.space(1)
              color: lineRow.lineColor
              opacity: 0.75
            }

            Text {
              id: lineTxt
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(6)
              textFormat: Text.PlainText
              text: lineRow.lineStr
              color: lineRow.lineColor
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WrapAnywhere
            }

            MouseArea {
              id: lineMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: logsTab.copySingleLine(lineRow.index, lineRow.lineStr)
            }
          }
        }
      }
    }

    // Floating scroll-to-top / scroll-to-bottom quick buttons
    Column {
      visible: logsTab.displayLines.length > 0 && logContent.implicitHeight > logFlick.height
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: Style.space(8)
      spacing: Style.space(4)

      Rectangle {
        width: Style.space(24)
        height: Style.space(24)
        radius: Style.space(4)
        color: Qt.alpha(Commons.Color.popups.text, upMouse.containsMouse ? 0.18 : 0.10)
        border.width: 1
        border.color: Qt.alpha(Commons.Color.popups.text, 0.15)
        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "↑"; color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
        MouseArea {
          id: upMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: logFlick.contentY = 0
        }
      }

      Rectangle {
        width: Style.space(24)
        height: Style.space(24)
        radius: Style.space(4)
        color: Qt.alpha(Commons.Color.popups.text, downMouse.containsMouse ? 0.18 : 0.10)
        border.width: 1
        border.color: Qt.alpha(Commons.Color.popups.text, 0.15)
        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "↓"; color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
        MouseArea {
          id: downMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: logFlick.contentY = Math.max(0, logContent.implicitHeight - logFlick.height)
        }
      }
    }
  }
}
