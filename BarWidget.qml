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
  property int currentTab: 0
  property bool dashboardExpanded: true
  property string logServiceId: "ssh"
  property string logText: ""
  property bool logLoading: false
  property int activeCount: 0
  property bool checking: false
  property var statusMap: ({})
  readonly property string checkScript: Qt.resolvedUrl("check.sh").toString().replace(/^file:\/\//, "")

  property var services: [
    {
      id: "ssh",
      icon: "󰢩",
      labelKey: "service.ssh",
      unit: "sshd.service",
      kind: "system",
      noteKey: "",
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "setup", "security", "sshd"],
      removeCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "remove", "security", "sshd"]
    },
    {
      id: "tailscale",
      icon: "󰖂",
      labelKey: "service.tailscale",
      unit: "tailscaled.service",
      kind: "system",
      noteKey: "",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "install", "service", "tailscale"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", "/home/fgm/.config/omarchy/plugins/fgm.remotely/scripts/tailscale-config.sh"],
      openCmd: ["xdg-open", "https://login.tailscale.com/admin/machines"]
    },
    {
      id: "wayvnc",
      icon: "󰢹",
      labelKey: "service.vnc",
      unit: "fgm-remotely-wayvnc.service",
      kind: "user-transient",
      noteKey: "note.vnc",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "wayvnc"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", "/home/fgm/.config/omarchy/plugins/fgm.remotely/scripts/vnc-config.sh"]
    },
    {
      id: "rdp",
      icon: "󰟀",
      labelKey: "service.rdp",
      unit: "xrdp.service",
      kind: "system",
      noteKey: "note.rdp",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "xrdp"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", "/home/fgm/.config/omarchy/plugins/fgm.remotely/scripts/rdp-config.sh"]
    },
    {
      id: "rustdesk",
      icon: "󰍹",
      labelKey: "service.rustdesk",
      unit: "rustdesk.service",
      kind: "system-or-process",
      noteKey: "note.rustdesk",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "rustdesk"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", "/home/fgm/.config/omarchy/plugins/fgm.remotely/scripts/rustdesk-config.sh"],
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

  function logCommandFor(id) {
    if (id === "ssh") return "journalctl -u sshd.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "tailscale") return "journalctl -u tailscaled.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "wayvnc") return "(journalctl --user -u fgm-remotely-wayvnc.service -n 80 --no-pager --output=short 2>&1; echo '---'; journalctl --user -u wayvnc.service -n 80 --no-pager --output=short 2>&1) | tail -n 80"
    if (id === "rdp") return "journalctl -u xrdp.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "rustdesk") return "(journalctl --user -u rustdesk.service -n 80 --no-pager --output=short 2>&1; echo '---'; journalctl -u rustdesk.service -n 80 --no-pager --output=short 2>&1) | tail -n 80"
    return "echo 'No logs configured'"
  }

  function refreshLogs() {
    if (logProc.running) return
    root.logLoading = true
    root.logText = ""
    logProc.command = ["bash", "-lc", root.logCommandFor(root.logServiceId)]
    logProc.running = true
  }

  onCurrentTabChanged: if (root.currentTab === 2) root.refreshLogs()
  onLogServiceIdChanged: if (root.currentTab === 2) root.refreshLogs()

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
        runDetached(["bash", "-lc", "mkdir -p ~/.config/wayvnc && [ -f ~/.config/wayvnc/config ] || printf 'address=127.0.0.1\\nport=5900\\nenable_auth=false\\n' > ~/.config/wayvnc/config; systemd-run --user --unit=fgm-remotely-wayvnc --collect --quiet wayvnc >/dev/null 2>&1 &"])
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

  Process {
    id: logProc
    command: ["bash", "-lc", "echo"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var t = String(text || "").trim()
        root.logText = t.length > 0 ? t : strings.t("logs.empty")
      }
    }
    onExited: function() { root.logLoading = false }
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
        if (root.currentTab === 2) root.refreshLogs()
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) {
          root.refresh()
          if (root.currentTab === 2) root.refreshLogs()
        }
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(420))
    contentHeight: popup.fittedContentHeight(contentColumn.implicitHeight)

    Column {
      id: contentColumn
      width: parent.width
      spacing: Style.space(12)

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

      Row {
        spacing: Style.space(16)

        Text {
          textFormat: Text.PlainText
          text: strings.t("tab.dashboard")
          color: root.currentTab === 0 ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: root.currentTab === 0
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.currentTab = 0
          }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("tab.config")
          color: root.currentTab === 1 ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: root.currentTab === 1
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.currentTab = 1
          }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("tab.logs")
          color: root.currentTab === 2 ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: root.currentTab === 2
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.currentTab = 2
          }
        }
      }

      Column {
        visible: root.currentTab === 0
        width: parent.width
        spacing: Style.space(10)

        Rectangle {
          width: parent.width
          height: summaryRow.implicitHeight + Style.space(20)
          radius: Style.space(10)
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
                text: strings.t("summary")
                color: Qt.alpha(Commons.Color.popups.text, 0.65)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                textFormat: Text.PlainText
                text: root.activeCount > 0 ? String(root.activeCount) + " / " + String(root.services.length) : strings.t("noActive")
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
                  width: root.services.length > 0 ? parent.width * (root.activeCount / root.services.length) : 0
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
                text: root.dashboardExpanded ? "▾" : "▸"
                color: Qt.alpha(Commons.Color.popups.text, 0.65)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }
            }
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dashboardExpanded = !root.dashboardExpanded
          }
        }

        Repeater {
          model: root.services
          delegate: Rectangle {
            required property var modelData
            visible: root.dashboardExpanded
            width: contentColumn.width
            height: dashRow.implicitHeight + Style.space(12)
            radius: Style.space(8)
            color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.08 : 0.03)
            border.width: 1
            border.color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.12 : 0.06)

            property var st: root.serviceState(modelData.id)
            property bool svcActive: st.active === "active"

            Row {
              id: dashRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(10)
              spacing: Style.space(10)

              Item {
                width: svcIcon.implicitWidth
                height: dashTextCol.implicitHeight
                Text {
                  id: svcIcon
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData.icon || "󰒍"
                  color: svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
              }

              Column {
                id: dashTextCol
                width: parent.width - svcIcon.implicitWidth - dashAction.implicitWidth - Style.space(20)
                spacing: Style.space(2)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t(modelData.labelKey)
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  font.bold: true
                  elide: Text.ElideRight
                  width: parent.width
                }

                Text {
                  textFormat: Text.PlainText
                  text: root.statusText(modelData)
                  color: Qt.alpha(Commons.Color.popups.text, 0.65)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                  width: parent.width
                }
              }

              Item {
                width: dashAction.implicitWidth
                height: dashTextCol.implicitHeight

                Text {
                  id: dashAction
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: !st.installed ? strings.t("install") : (svcActive ? strings.t("stop") : strings.t("start"))
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  opacity: (!st.installed && !modelData.installCmd) ? 0.4 : 1

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: st.installed || !!modelData.installCmd
                    onClicked: {
                      if (!st.installed && modelData.installCmd) root.runDetached(modelData.installCmd)
                      else root.toggleService(modelData)
                      root.refreshLater()
                    }
                  }
                }
              }
            }
          }
        }
      }

      Column {
        visible: root.currentTab === 1
        width: parent.width
        spacing: Style.space(10)

        Repeater {
          model: root.services
          delegate: Column {
            required property var modelData
            width: contentColumn.width
            spacing: Style.space(4)

            property var st: root.serviceState(modelData.id)
            property bool installed: st.installed
            property bool svcActive: st.active === "active"

            Row {
              width: parent.width
              spacing: Style.space(8)

              Text {
                id: cfgIcon
                textFormat: Text.PlainText
                text: modelData.icon || "󰒍"
                color: svcActive ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              Text {
                textFormat: Text.PlainText
                text: strings.t(modelData.labelKey)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
                width: parent.width - cfgIcon.implicitWidth - cfgStatus.implicitWidth - Style.space(16)
                elide: Text.ElideRight
              }

              Text {
                id: cfgStatus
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
                    if (!installed && modelData.installCmd) root.runDetached(modelData.installCmd)
                    else root.toggleService(modelData)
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

            Rectangle {
              width: parent.width
              height: 1
              color: Qt.alpha(Commons.Color.popups.text, 0.08)
            }
          }
        }
      }

      Column {
        visible: root.currentTab === 2
        width: parent.width
        spacing: Style.space(10)

        Flow {
          width: parent.width
          spacing: Style.space(10)

          Repeater {
            model: root.services
            delegate: Text {
              required property var modelData
              textFormat: Text.PlainText
              text: strings.t(modelData.labelKey)
              color: root.logServiceId === modelData.id ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.55)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              font.bold: root.logServiceId === modelData.id
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.logServiceId = modelData.id
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("refresh")
            color: Qt.alpha(Commons.Color.popups.text, 0.65)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.refreshLogs()
            }
          }
        }

        Rectangle {
          width: parent.width
          height: Style.space(260)
          radius: Style.space(8)
          color: Qt.alpha(Commons.Color.popups.text, 0.04)
          border.width: 1
          border.color: Qt.alpha(Commons.Color.popups.text, 0.08)
          clip: true

          Flickable {
            id: logFlick
            anchors.fill: parent
            anchors.margins: Style.space(10)
            contentWidth: width
            contentHeight: logTextItem.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Text {
              id: logTextItem
              width: logFlick.width
              textFormat: Text.PlainText
              text: root.logLoading ? strings.t("logs.loading") : (root.logText.length > 0 ? root.logText : strings.t("logs.empty"))
              color: Qt.alpha(Commons.Color.popups.text, 0.85)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WrapAnywhere
            }
          }
        }
      }
    }
  }
}
