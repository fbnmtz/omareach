import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "fgm.remotely"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property int activeCount: 0
  property bool checking: false
  property var statusMap: ({})
  readonly property string checkScript: Qt.resolvedUrl("check.sh").toString().replace(/^file:\/\//, "")

  property var services: [
    {
      id: "ssh",
      labelKey: "service.ssh",
      unit: "sshd.service",
      kind: "system",
      noteKey: "",
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "setup", "security", "sshd"],
      removeCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "remove", "security", "sshd"]
    },
    {
      id: "tailscale",
      labelKey: "service.tailscale",
      unit: "tailscaled.service",
      kind: "system",
      noteKey: "",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "install", "service", "tailscale"],
      openCmd: ["xdg-open", "https://login.tailscale.com/admin/machines"]
    },
    {
      id: "wayvnc",
      labelKey: "service.vnc",
      unit: "fgm-remotely-wayvnc.service",
      kind: "user-transient",
      noteKey: "note.vnc",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "wayvnc"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", "/home/fgm/.config/omarchy/plugins/fgm.remotely/vnc-config.sh"]
    },
    {
      id: "rdp",
      labelKey: "service.rdp",
      unit: "xrdp.service",
      kind: "system",
      noteKey: "note.rdp",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "xrdp"]
    },
    {
      id: "rustdesk",
      labelKey: "service.rustdesk",
      unit: "rustdesk.service",
      kind: "system-or-process",
      noteKey: "note.rustdesk",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "rustdesk"],
      openCmd: ["bash", "-lc", "command -v rustdesk >/dev/null && rustdesk >/dev/null 2>&1 &"]
    }
  ]

  function close() { popupOpen = false }

  function serviceState(id) {
    var s = root.statusMap[id]
    if (!s) return { installed: false, enabled: "unknown", active: "inactive" }
    return s
  }

  function isActiveState(id) {
    return serviceState(id).active === "active"
  }

  function refresh() {
    if (checkProc.running) return
    root.checking = true
    checkProc.running = true
  }

  function refreshLater() {
    refreshLaterTimer.restart()
  }

  function updateStatus(raw) {
    var map = {}
    var count = 0
    try {
      var arr = JSON.parse(raw)
      for (var i = 0; i < arr.length; i++) {
        var it = arr[i]
        if (!it || !it.id) continue
        map[it.id] = it
        if (it.active === "active") count++
      }
    } catch (e) {
      // Keep previous state on parse failure.
    }
    root.statusMap = map
    root.activeCount = count
  }

  function runDetached(cmd) {
    Quickshell.execDetached(cmd)
  }

  function runPkexec(cmdArray, reason) {
    var cmd = cmdArray.map(function(part) {
      return "'" + String(part).replace(/'/g, "'\\''") + "'"
    }).join(" ")
    var reasonArg = String(reason).replace(/'/g, "'\\''")
    var script = "cmd=(" + cmd + "); omarchy-shell -q omarchy.polkit expect \"${cmd[*]}\" '" + reasonArg + "'; pkexec \"${cmd[@]}\""
    Quickshell.execDetached(["bash", "-lc", script])
  }

  function toggleService(svc) {
    var st = serviceState(svc.id)
    if (!st.installed) return
    var action = st.active === "active" ? "stop" : "start"
    if (svc.id === "wayvnc") {
      if (st.active === "active") {
        runDetached(["bash", "-lc", "systemctl --user stop fgm-remotely-wayvnc >/dev/null 2>&1 || pkill -x wayvnc || true"])
      } else {
        runDetached(["bash", "-lc", "systemd-run --user --unit=fgm-remotely-wayvnc --collect --quiet wayvnc >/dev/null 2>&1 &"])
      }
      root.refreshLater()
      return
    }
    if (svc.id === "rustdesk") {
      if (st.active === "active") {
        runDetached(["bash", "-lc", "systemctl --user stop rustdesk >/dev/null 2>&1 || pkill -x rustdesk || true"])
      } else {
        runDetached(["bash", "-lc", "command -v rustdesk >/dev/null && rustdesk >/dev/null 2>&1 &"])
      }
      root.refreshLater()
      return
    }
    var reason = st.active === "active"
      ? "Remotely needs to stop " + svc.unit
      : "Remotely needs to start " + svc.unit
    runPkexec(["systemctl", action, svc.unit], reason)
    root.refreshLater()
  }

  function serviceActionLabel(svc) {
    var st = serviceState(svc.id)
    if (!st.installed) return strings.t("install")
    return st.active === "active" ? strings.t("stop") : strings.t("start")
  }

  function statusText(svc) {
    var st = serviceState(svc.id)
    if (!st.installed) return strings.t("notInstalled")
    if (st.active === "active") return strings.t("active")
    if (st.enabled === "enabled") return strings.t("enabled")
    if (st.enabled === "disabled") return strings.t("disabled")
    return strings.t("inactive")
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Component.onCompleted: refresh()

  Process {
    id: checkProc
    command: ["bash", root.checkScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateStatus(text)
    }
    onExited: function() { root.checking = false }
  }

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  Timer {
    id: refreshLaterTimer
    interval: 1500
    repeat: false
    onTriggered: root.refresh()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰢹"
    active: root.activeCount > 0
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.refresh()
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) root.refresh()
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(360))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: strings.t("title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          width: parent.width - refreshLabel.implicitWidth - Style.space(8)
          elide: Text.ElideRight
        }

        Text {
          id: refreshLabel
          textFormat: Text.PlainText
          text: strings.t("refresh")
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.refresh()
          }
        }
      }

      Repeater {
        model: root.services
        delegate: Column {
          required property var modelData
          width: column.width
          spacing: Style.space(2)

          property var st: root.serviceState(modelData.id)
          property bool installed: st.installed
          property bool svcActive: st.active === "active"

          Row {
            width: parent.width
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: strings.t(modelData.labelKey)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
              width: parent.width - statusLabel.implicitWidth - Style.space(8)
              elide: Text.ElideRight
            }

            Text {
              id: statusLabel
              textFormat: Text.PlainText
              text: root.statusText(modelData)
              color: svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.65)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }

          Text {
            visible: modelData.noteKey !== ""
            textFormat: Text.PlainText
            text: modelData.noteKey !== "" ? strings.t(modelData.noteKey) : ""
            color: Qt.alpha(Commons.Color.popups.text, 0.65)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
            width: parent.width
          }

          Row {
            spacing: Style.space(12)

            Text {
              textFormat: Text.PlainText
              text: root.serviceActionLabel(modelData)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              opacity: (installed || modelData.installCmd) ? 1 : 0.4

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: installed || !!modelData.installCmd
                onClicked: {
                  if (!installed && modelData.installCmd) {
                    root.runDetached(modelData.installCmd)
                  } else {
                    root.toggleService(modelData)
                  }
                  root.refreshLater()
                }
              }
            }

            Text {
              visible: !!modelData.setupCmd
              textFormat: Text.PlainText
              text: strings.t("setup")
              color: Qt.alpha(Commons.Color.popups.text, 0.65)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.runDetached(modelData.setupCmd)
              }
            }

            Text {
              visible: !!modelData.removeCmd
              textFormat: Text.PlainText
              text: strings.t("remove")
              color: Qt.alpha(Commons.Color.popups.text, 0.65)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.runDetached(modelData.removeCmd)
              }
            }

            Text {
              visible: !!modelData.openCmd && installed
              textFormat: Text.PlainText
              text: strings.t("open")
              color: Qt.alpha(Commons.Color.popups.text, 0.65)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.runDetached(modelData.openCmd)
              }
            }
          }
        }
      }
    }
  }
}
