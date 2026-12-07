import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: v2Tab
  required property var root
  required property var strings

  spacing: Style.space(10)

  readonly property var svc: root.v2ServiceObj()
  readonly property var st: root.serviceState(svc.id)
  readonly property var stats: root.serviceStats(svc.id)
  readonly property var det: root.v2Details || ({})
  readonly property bool svcActive: st.active === "active"
  readonly property var histogramData: det.histogram || [0,0,0,0,0,0,0,0,0,0,0,0]
  readonly property int loginCount: Number(det.logins || 0)
  readonly property int failedCount: Number(det.failed || 0)
  readonly property var peersList: det.peers || []
  readonly property var detailsList: det.details || []
  readonly property var rangeAxis: ({
    "1h":  { left: "-1h",  mid: "-30m" },
    "6h":  { left: "-6h",  mid: "-3h" },
    "12h": { left: "-12h", mid: "-6h" },
    "24h": { left: "-24h", mid: "-12h" },
    "7d":  { left: "-7d",  mid: "-3d" },
    "30d": { left: "-30d", mid: "-15d" },
    "6m":  { left: "-6m",  mid: "-3m" },
    "1y":  { left: "-1y",  mid: "-6m" }
  })[v2Tab.root.v2Range] || { left: "-12h", mid: "-6h" }

  onHistogramDataChanged: activityCanvas.requestPaint()
  onLoginCountChanged: healthCanvas.requestPaint()
  onFailedCountChanged: healthCanvas.requestPaint()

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
          text: v2Tab.strings.t("summary")
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          textFormat: Text.PlainText
          text: v2Tab.root.activeCount > 0 ? String(v2Tab.root.activeCount) + " / " + String(v2Tab.root.services.length) : v2Tab.strings.t("noActive")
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
            width: v2Tab.root.services.length > 0 ? parent.width * (v2Tab.root.activeCount / v2Tab.root.services.length) : 0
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
          text: v2Tab.root.dashboardExpanded ? "▾" : "▸"
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: v2Tab.root.dashboardExpanded = !v2Tab.root.dashboardExpanded
    }
  }

  Column {
    visible: v2Tab.root.dashboardExpanded
    width: parent.width
    spacing: Style.space(10)

    RowLayout {
      id: v2SubtabRow
      width: parent.width
      spacing: Style.space(5)

      Repeater {
        model: v2Tab.root.services
        delegate: Button {
          required property var modelData
          Layout.fillWidth: true
          text: v2Tab.strings.t(modelData.labelKey)
          fontSize: Style.font.bodySmall
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          horizontalPadding: Style.space(6)
          verticalPadding: Style.spacing.controlPaddingY
          bordered: true
          active: v2Tab.root.v2ServiceId === modelData.id
          onClicked: v2Tab.root.v2ServiceId = modelData.id
        }
      }
    }

  Rectangle {
    id: v2HeroCard
    width: parent.width
    height: v2HeroRow.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    color: Qt.alpha(Commons.Color.popups.text, v2Tab.svcActive ? 0.08 : 0.04)
    border.width: 1
    border.color: Qt.alpha(Commons.Color.popups.text, v2Tab.svcActive ? 0.14 : 0.08)

    Row {
      id: v2HeroRow
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Style.space(12)
      spacing: Style.space(10)

      Text {
        id: v2Icon
        textFormat: Text.PlainText
        text: v2Tab.svc.icon || "󰒍"
        color: v2Tab.svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.45)
        font.family: Style.font.family
        font.pixelSize: Style.font.display
        anchors.verticalCenter: parent.verticalCenter
      }

      Column {
        width: parent.width - v2Icon.implicitWidth - v2Controls.implicitWidth - Style.space(20)
        spacing: Style.space(2)
        anchors.verticalCenter: parent.verticalCenter

        Row {
          spacing: Style.space(8)
          Text {
            textFormat: Text.PlainText
            text: v2Tab.strings.t(v2Tab.svc.labelKey)
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Text {
            textFormat: Text.PlainText
            text: "● " + v2Tab.root.statusText(v2Tab.svc)
            color: v2Tab.svcActive ? "#9ece6a" : Qt.alpha(Commons.Color.popups.text, 0.55)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        Text {
          textFormat: Text.PlainText
          text: (v2Tab.stats.uptime && String(v2Tab.stats.uptime).length > 0)
            ? (v2Tab.strings.t("stats.uptime") + ": " + v2Tab.stats.uptime + (v2Tab.stats.uptimeSince ? (" (" + v2Tab.stats.uptimeSince + ")") : ""))
            : (v2Tab.svc.noteKey ? v2Tab.strings.t(v2Tab.svc.noteKey) : v2Tab.svc.unit)
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
          width: parent.width
        }
      }

      Row {
        id: v2Controls
        spacing: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter

        Button {
          visible: !!v2Tab.svc.setupCmd
          text: v2Tab.strings.t("setup")
          fontSize: Style.font.bodySmall
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          bordered: true
          onClicked: v2Tab.root.runDetached(v2Tab.svc.setupCmd)
        }

        ToggleSwitch {
          visible: v2Tab.st.installed
          checked: v2Tab.svcActive
          trackHeight: Style.space(16)
          foreground: Commons.Color.popups.text
          anchors.verticalCenter: parent.verticalCenter
          onToggled: {
            v2Tab.root.toggleService(v2Tab.svc)
            v2Tab.root.refreshLater()
          }
        }

        Button {
          visible: !v2Tab.st.installed
          text: v2Tab.strings.t("install")
          fontSize: Style.font.bodySmall
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          bordered: true
          enabled: !!v2Tab.svc.installCmd
          onClicked: {
            if (v2Tab.svc.installCmd) v2Tab.root.runDetached(v2Tab.svc.installCmd)
            v2Tab.root.refreshLater()
          }
        }
      }
    }
  }

  Row {
    id: v2KpiRow
    width: parent.width
    spacing: Style.space(8)
    readonly property real cardWidth: (width - spacing * 3) / 4

    Repeater {
      model: [
        { label: v2Tab.strings.t("v2.active"), value: String(v2Tab.det.active !== undefined ? v2Tab.det.active : (v2Tab.stats.activeConnections || "0")), accent: v2Tab.svcActive ? "#9ece6a" : Commons.Color.popups.text },
        { label: v2Tab.strings.t("v2.logins"), value: String(v2Tab.loginCount), accent: "#7aa2f7" },
        { label: v2Tab.strings.t("v2.failed"), value: String(v2Tab.failedCount), accent: v2Tab.failedCount > 0 ? "#ff6b6b" : Commons.Color.popups.text },
        { label: v2Tab.strings.t("v2.resources"), value: (v2Tab.det.memory || "-") + " · " + (v2Tab.det.cpu || "-"), accent: Commons.Color.popups.text }
      ]
      delegate: Rectangle {
        required property var modelData
        width: v2KpiRow.cardWidth
        height: kpiCol.implicitHeight + Style.space(16)
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.04)
        border.width: 1
        border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

        Column {
          id: kpiCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.margins: Style.space(10)
          spacing: Style.space(3)

          Text {
            textFormat: Text.PlainText
            text: modelData.label
            color: Qt.alpha(Commons.Color.popups.text, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
            width: parent.width
          }

          Text {
            textFormat: Text.PlainText
            text: modelData.value
            color: modelData.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
            width: parent.width
          }
        }
      }
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(8)

    Rectangle {
      width: (parent.width - Style.space(8)) * 0.58
      height: Style.space(132)
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(6)

        Item {
          width: parent.width
          implicitHeight: Math.max(actHeader.implicitHeight, rangeBadge.implicitHeight)

          PanelSectionHeader {
            id: actHeader
            text: v2Tab.strings.t("v2.activityTitle") + " (" + v2Tab.root.v2Range.toUpperCase() + ")"
            foreground: Commons.Color.popups.text
            fontFamily: Style.font.family
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            id: rangeBadge
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: v2Tab.root.v2Range + " ↻"
            color: "#7aa2f7"
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
        }

        Canvas {
          id: activityCanvas
          width: parent.width
          height: parent.height - Style.space(40)
          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var data = v2Tab.histogramData || [0,0,0,0,0,0,0,0,0,0,0,0]
            var maxVal = 1
            for (var i = 0; i < data.length; i++) {
              if (data[i] > maxVal) maxVal = data[i]
            }
            ctx.strokeStyle = "rgba(192, 202, 245, 0.12)"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(0, height - 1)
            ctx.lineTo(width, height - 1)
            ctx.moveTo(0, Math.round(height / 2))
            ctx.lineTo(width, Math.round(height / 2))
            ctx.stroke()

            var n = data.length
            var gap = 4
            var barW = Math.max(4, (width - gap * (n - 1)) / n)
            for (var j = 0; j < n; j++) {
              var val = Number(data[j] || 0)
              var h = val > 0 ? Math.max(4, Math.round((val / maxVal) * (height - 6))) : 2
              var x = j * (barW + gap)
              var y = height - h
              ctx.fillStyle = val > 0 ? "#7aa2f7" : "rgba(192, 202, 245, 0.18)"
              ctx.fillRect(x, y, barW, h)
            }
          }
        }

        Item {
          width: parent.width
          implicitHeight: axisLeft.implicitHeight
          Text { id: axisLeft; anchors.left: parent.left; textFormat: Text.PlainText; text: v2Tab.rangeAxis.left; color: Qt.alpha(Commons.Color.popups.text, 0.5); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
          Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: v2Tab.rangeAxis.mid; color: Qt.alpha(Commons.Color.popups.text, 0.5); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
          Text { anchors.right: parent.right; textFormat: Text.PlainText; text: "Now"; color: Qt.alpha(Commons.Color.popups.text, 0.5); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: v2Tab.root.cycleV2Range()
      }
    }

    Rectangle {
      width: (parent.width - Style.space(8)) * 0.42
      height: Style.space(132)
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(8)

        PanelSectionHeader {
          text: v2Tab.strings.t("v2.healthTitle")
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
        }

        Canvas {
          id: healthCanvas
          width: parent.width
          height: parent.height - Style.space(42)
          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var ok = v2Tab.loginCount
            var err = v2Tab.failedCount
            var total = ok + err
            var ratio = total > 0 ? (ok / total) : 0

            var cx = width / 2
            var cy = height * 0.66
            var radius = Math.min(width * 0.36, height * 0.56)
            var lineW = Math.max(6, Math.round(radius * 0.22))
            var startAng = Math.PI * 0.82
            var sweepAng = Math.PI * 1.36
            var endAng = startAng + sweepAng

            ctx.lineCap = "round"
            ctx.lineWidth = lineW

            // Track arc
            ctx.strokeStyle = "rgba(192, 202, 245, 0.14)"
            ctx.beginPath()
            ctx.arc(cx, cy, radius, startAng, endAng, false)
            ctx.stroke()

            // Value arc
            if (total > 0 && ratio > 0) {
              var valEnd = startAng + sweepAng * ratio
              ctx.strokeStyle = ratio >= 0.8 ? "#9ece6a" : (ratio >= 0.5 ? "#f2cc60" : "#ff6b6b")
              ctx.beginPath()
              ctx.arc(cx, cy, radius, startAng, valEnd, false)
              ctx.stroke()
            } else if (total > 0 && ratio === 0) {
              ctx.strokeStyle = "#ff6b6b"
              ctx.beginPath()
              ctx.arc(cx, cy, radius, startAng, endAng, false)
              ctx.stroke()
            }
          }

          Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Style.space(4)
            textFormat: Text.PlainText
            text: {
              var tot = v2Tab.loginCount + v2Tab.failedCount
              if (tot <= 0) return "--"
              return Math.round((v2Tab.loginCount / tot) * 100) + "%"
            }
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
        }

        Item {
          width: parent.width
          implicitHeight: legendOk.implicitHeight
          Text { id: legendOk; anchors.left: parent.left; textFormat: Text.PlainText; text: "● " + v2Tab.strings.t("v2.success") + ": " + v2Tab.loginCount; color: "#9ece6a"; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
          Text { anchors.right: parent.right; textFormat: Text.PlainText; text: "● " + v2Tab.strings.t("v2.errors") + ": " + v2Tab.failedCount; color: v2Tab.failedCount > 0 ? "#ff6b6b" : Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
        }
      }
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(8)

    Rectangle {
      width: (parent.width - Style.space(8)) * 0.58
      height: Style.space(126)
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(6)

        PanelSectionHeader {
          text: v2Tab.strings.t("v2.detailsTitle")
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
        }

        Grid {
          width: parent.width
          columns: 2
          columnSpacing: Style.space(12)
          rowSpacing: Style.space(6)

          Repeater {
            model: v2Tab.detailsList
            delegate: Column {
              required property var modelData
              width: (parent.width - Style.space(12)) / 2
              spacing: Style.space(1)
              Text { textFormat: Text.PlainText; text: String(modelData.label || ""); color: Qt.alpha(Commons.Color.popups.text, 0.55); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; elide: Text.ElideRight; width: parent.width }
              Text { textFormat: Text.PlainText; text: String(modelData.value || "-"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; elide: Text.ElideRight; width: parent.width }
            }
          }
        }
      }
    }

    Rectangle {
      width: (parent.width - Style.space(8)) * 0.42
      height: Style.space(126)
      radius: Style.cornerRadius
      color: Qt.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.08)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(6)

        PanelSectionHeader {
          text: v2Tab.strings.t("v2.peersTitle")
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
        }

        Text {
          visible: v2Tab.peersList.length === 0
          textFormat: Text.PlainText
          text: v2Tab.strings.t("v2.noPeers")
          color: Qt.alpha(Commons.Color.popups.text, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: v2Tab.peersList
          delegate: Text {
            required property var modelData
            textFormat: Text.PlainText
            text: "● " + String(modelData)
            color: "#9ece6a"
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
            width: parent.width
          }
        }
      }
    }
  }
  }
}
