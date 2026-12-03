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
  property var logLines: []
  property bool logLoading: false
  property int activeCount: 0
  property bool checking: false
  property bool statsChecking: false
  property var statusMap: ({})
  property var statsMap: ({})
  readonly property string checkScript: Qt.resolvedUrl("scripts/check.sh").toString().replace(/^file:\/\//, "")
  readonly property string statsScript: Qt.resolvedUrl("scripts/stats.sh").toString().replace(/^file:\/\//, "")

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
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "aur", "add", "xrdp"],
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
    root.refreshStats()
  }

  function refreshLater() {
    refreshLaterTimer.restart()
  }

  function serviceStats(id) {
    var s = root.statsMap[id]
    if (!s) return { uptime: "", activeConnections: "-", totalConnections: "-", extra: "" }
    return s
  }

  function refreshStats() {
    if (statsProc.running) return
    root.statsChecking = true
    statsProc.running = true
  }

  function updateStats(raw) {
    var map = {}
    try {
      var arr = JSON.parse(raw)
      for (var i = 0; i < arr.length; i++) {
        var it = arr[i]
        if (!it || !it.id) continue
        map[it.id] = it
      }
    } catch (e) {
    }
    root.statsMap = map
  }

  function logCommandFor(id) {
    if (id === "ssh") return "journalctl -u sshd.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "tailscale") return "journalctl -u tailscaled.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "wayvnc") return "(journalctl --user -u fgm-remotely-wayvnc.service -n 80 --no-pager --output=short 2>&1; echo '---'; journalctl --user -u wayvnc.service -n 80 --no-pager --output=short 2>&1) | tail -n 80"
    if (id === "rdp") return "journalctl -u xrdp.service -n 80 --no-pager --output=short 2>&1 | tail -n 80"
    if (id === "rustdesk") return "(journalctl --user -u rustdesk.service -n 80 --no-pager --output=short 2>&1; echo '---'; journalctl -u rustdesk.service -n 80 --no-pager --output=short 2>&1) | tail -n 80"
    return "echo 'No logs configured'"
  }

  function fullLogCommandFor(id) {
    if (id === "ssh") return "journalctl -u sshd.service --no-pager --output=short | less +G"
    if (id === "tailscale") return "journalctl -u tailscaled.service --no-pager --output=short | less +G"
    if (id === "wayvnc") return "(journalctl --user -u fgm-remotely-wayvnc.service --no-pager --output=short; echo '---'; journalctl --user -u wayvnc.service --no-pager --output=short) | less +G"
    if (id === "rdp") return "journalctl -u xrdp.service --no-pager --output=short | less +G"
    if (id === "rustdesk") return "(journalctl --user -u rustdesk.service --no-pager --output=short; echo '---'; journalctl -u rustdesk.service --no-pager --output=short) | less +G"
    return "echo 'No logs configured' | less"
  }

  function logLineColor(line) {
    var t = String(line).toLowerCase()
    if (t.indexOf("error") !== -1 || t.indexOf("failed") !== -1 || t.indexOf("fatal") !== -1 || t.indexOf("critical") !== -1)
      return "#ff6b6b"
    if (t.indexOf("warn") !== -1) return "#f2cc60"
    if (t.indexOf("start") !== -1 || t.indexOf("active") !== -1 || t.indexOf("listening") !== -1 || t.indexOf("connected") !== -1)
      return "#7ee787"
    if (t.indexOf("stop") !== -1 || t.indexOf("inactive") !== -1 || t.indexOf("disabled") !== -1)
      return Qt.alpha(Commons.Color.popups.text, 0.75)
    return Qt.alpha(Commons.Color.popups.text, 0.85)
  }

  function updateLogLines(raw) {
    var t = String(raw || "").replace(/\r\n/g, "\n").trim()
    if (t.length === 0) {
      root.logText = ""
      root.logLines = []
      return
    }
    root.logText = t
    var parts = t.split("\n")
    var out = []
    for (var i = 0; i < parts.length; i++) out.push(parts[i])
    root.logLines = out
  }

  function refreshLogs() {
    if (logProc.running) return
    root.logLoading = true
    root.logText = ""
    root.logLines = []
    logProc.command = ["bash", "-lc", root.logCommandFor(root.logServiceId)]
    logProc.running = true
  }

  function openFullLog() {
    root.runDetached(["omarchy-launch-floating-terminal-with-presentation", "bash", "-lc", root.fullLogCommandFor(root.logServiceId)])
  }

  onCurrentTabChanged: {
    if (root.currentTab === 2) root.refreshLogs()
    if (root.currentTab === 0) root.refresh()
    refreshTimer.restart()
  }
  onLogServiceIdChanged: if (root.currentTab === 2) root.refreshLogs()
  onPopupOpenChanged: refreshTimer.restart()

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
    var optimistic = JSON.parse(JSON.stringify(root.statusMap || {}))
    if (!optimistic[svc.id]) optimistic[svc.id] = { id: svc.id, installed: true, enabled: "unknown", active: "inactive" }
    optimistic[svc.id].active = st.active === "active" ? "inactive" : "active"
    root.statusMap = optimistic
    var count = 0
    for (var k in optimistic) if (optimistic[k] && optimistic[k].active === "active") count++
    root.activeCount = count
    if (svc.id === "wayvnc") {
      if (st.active === "active") {
        runDetached(["bash", "-lc", "systemctl --user stop fgm-remotely-wayvnc >/dev/null 2>&1 || pkill -x wayvnc || true"])
      } else {
        runDetached(["bash", "-lc", "mkdir -p ~/.config/wayvnc && [ -f ~/.config/wayvnc/config ] || printf 'address=127.0.0.1\\nport=5900\\nenable_auth=false\\n' > ~/.config/wayvnc/config; if [ -f ~/.config/systemd/user/fgm-remotely-wayvnc.service ]; then systemctl --user start fgm-remotely-wayvnc.service >/dev/null 2>&1; else systemd-run --user --unit=fgm-remotely-wayvnc --collect --quiet wayvnc >/dev/null 2>&1 & fi"])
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

  function toggleAutostart(svc) {
    var st = serviceState(svc.id)
    if (!st.installed) return
    var enabling = st.enabled !== "enabled"
    var optimistic = JSON.parse(JSON.stringify(root.statusMap || {}))
    if (!optimistic[svc.id]) optimistic[svc.id] = { id: svc.id, installed: true, enabled: "unknown", active: "inactive" }
    optimistic[svc.id].enabled = enabling ? "enabled" : "disabled"
    root.statusMap = optimistic

    if (svc.id === "wayvnc") {
      var cmd = enabling
        ? "mkdir -p ~/.config/systemd/user && cat > ~/.config/systemd/user/fgm-remotely-wayvnc.service << 'UNIT'\n[Unit]\nDescription=Remotely WayVNC\nAfter=graphical-session.target\n\n[Service]\nExecStart=/usr/bin/wayvnc\nRestart=on-failure\n\n[Install]\nWantedBy=default.target\nUNIT\nsystemctl --user stop fgm-remotely-wayvnc.service >/dev/null 2>&1 || true; systemctl --user reset-failed fgm-remotely-wayvnc.service >/dev/null 2>&1 || true; systemctl --user daemon-reload && systemctl --user enable fgm-remotely-wayvnc.service"
        : "systemctl --user disable fgm-remotely-wayvnc.service >/dev/null 2>&1 || true"
      runDetached(["bash", "-lc", cmd])
      root.refreshLater()
      return
    }

    if (svc.id === "rustdesk") {
      var rcmd = enabling
        ? "systemctl --user enable rustdesk.service >/dev/null 2>&1 || pkexec systemctl enable rustdesk.service"
        : "systemctl --user disable rustdesk.service >/dev/null 2>&1 || pkexec systemctl disable rustdesk.service"
      runDetached(["bash", "-lc", rcmd])
      root.refreshLater()
      return
    }

    var action = enabling ? "enable" : "disable"
    var reason = enabling ? "Remotely needs to enable " + svc.unit : "Remotely needs to disable " + svc.unit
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
    id: statsProc
    command: ["bash", root.statsScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateStats(text)
    }
    onExited: function() { root.statsChecking = false }
  }

  Process {
    id: logProc
    command: ["bash", "-lc", "echo"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateLogLines(text)
    }
    onExited: function() { root.logLoading = false }
  }

  Timer {
    id: refreshTimer
    interval: (root.popupOpen && root.currentTab === 0) ? 3000 : 60000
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

      PanelHero {
        id: hero
        width: parent.width
        title: strings.t("title")
        meta: root.activeCount > 0 ? (root.activeCount + "/" + root.services.length + " " + strings.t("active")) : strings.t("noActive")
        foreground: Commons.Color.popups.text
        fontFamily: Style.font.family
        iconOpacity: root.activeCount > 0 ? 1.0 : 0.5
        iconComponent: Component {
          Text {
            textFormat: Text.PlainText
            text: "󰢹"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.display
          }
        }
        trailingControl: Component {
          Item {
            id: refreshBtn
            implicitWidth: refreshIcon.implicitWidth + Style.space(8)
            implicitHeight: refreshIcon.implicitHeight + Style.space(8)

            Text {
              id: refreshIcon
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "󰑐"
              color: refreshMouse.containsMouse ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
            }

            MouseArea {
              id: refreshMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.refresh()
            }

            PanelToolTip {
              visible: refreshMouse.containsMouse
              text: strings.t("refresh")
              fontFamily: Style.font.family
            }
          }
        }
      }

      PanelSeparator {
        foreground: Commons.Color.popups.text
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
            height: statCol.implicitHeight + Style.space(20)
            radius: Style.space(10)
            color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.08 : 0.03)
            border.width: 1
            border.color: Qt.alpha(Commons.Color.popups.text, svcActive ? 0.12 : 0.06)

            property var st: root.serviceState(modelData.id)
            property var stats: root.serviceStats(modelData.id)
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
                      root.toggleService(modelData)
                      root.refreshLater()
                    }
                  }

                  Text {
                    id: installAction
                    visible: !st.installed
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: strings.t("install")
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    opacity: modelData.installCmd ? 1 : 0.4
                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      enabled: !!modelData.installCmd
                      onClicked: {
                        if (modelData.installCmd) root.runDetached(modelData.installCmd)
                        root.refreshLater()
                      }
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
                  Text { textFormat: Text.PlainText; text: strings.t("stats.uptime"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  Text {
                    id: uptimeValue
                    textFormat: Text.PlainText
                    text: {
                      if (uptimeHover.containsMouse && stats.uptimeSince && String(stats.uptimeSince).length > 0)
                        return String(stats.uptimeSince)
                      if (stats.uptime && String(stats.uptime).length > 0)
                        return String(stats.uptime)
                      return strings.t("stats.none")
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
                  Text { textFormat: Text.PlainText; text: strings.t("stats.active"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  Text { textFormat: Text.PlainText; text: (stats.activeConnections !== undefined && String(stats.activeConnections) !== "") ? String(stats.activeConnections) : strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; width: parent.width }
                }

                Column {
                  width: (parent.width - Style.space(12)) / 2
                  spacing: Style.space(1)
                  Text { textFormat: Text.PlainText; text: strings.t("stats.total"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  Text { textFormat: Text.PlainText; text: (stats.totalConnections !== undefined && String(stats.totalConnections) !== "") ? String(stats.totalConnections) : strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; width: parent.width }
                }

                Column {
                  width: (parent.width - Style.space(12)) / 2
                  spacing: Style.space(1)
                  Text { textFormat: Text.PlainText; text: strings.t("stats.extra"); color: Qt.alpha(Commons.Color.popups.text, 0.6); font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
                  Text { textFormat: Text.PlainText; text: (stats.extra && String(stats.extra).length > 0) ? String(stats.extra) : strings.t("stats.none"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; wrapMode: Text.WrapAnywhere; width: parent.width }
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
              visible: installed
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: strings.t("autostart")
                color: Qt.alpha(Commons.Color.popups.text, 0.75)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                width: parent.width - cfgAutostart.implicitWidth - Style.space(8)
                elide: Text.ElideRight
              }

              ToggleSwitch {
                id: cfgAutostart
                checked: st.enabled === "enabled"
                trackHeight: Style.space(16)
                foreground: Commons.Color.popups.text
                onToggled: {
                  root.toggleAutostart(modelData)
                  root.refreshLater()
                }
              }
            }

            Row {
              spacing: Style.space(12)

              Item {
                implicitWidth: installed ? cfgToggle.implicitWidth : cfgInstall.implicitWidth
                implicitHeight: Math.max(cfgToggle.implicitHeight, cfgInstall.implicitHeight)

                ToggleSwitch {
                  id: cfgToggle
                  visible: installed
                  checked: svcActive
                  trackHeight: Style.space(16)
                  foreground: Commons.Color.popups.text
                  onToggled: {
                    root.toggleService(modelData)
                    root.refreshLater()
                  }
                }

                Text {
                  id: cfgInstall
                  visible: !installed
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: strings.t("install")
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  opacity: modelData.installCmd ? 1 : 0.4
                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: !!modelData.installCmd
                    onClicked: {
                      if (modelData.installCmd) root.runDetached(modelData.installCmd)
                      root.refreshLater()
                    }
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

          Text {
            textFormat: Text.PlainText
            text: strings.t("logs.openFull")
            color: Qt.alpha(Commons.Color.popups.text, 0.65)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openFullLog()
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
            contentHeight: logContent.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
              id: logContent
              width: logFlick.width
              spacing: Style.space(2)

              Text {
                visible: root.logLoading || root.logLines.length === 0
                textFormat: Text.PlainText
                text: root.logLoading ? strings.t("logs.loading") : strings.t("logs.empty")
                color: Qt.alpha(Commons.Color.popups.text, 0.65)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.WrapAnywhere
                width: parent.width
              }

              Repeater {
                model: root.logLoading ? [] : root.logLines
                delegate: Text {
                  required property var modelData
                  width: logContent.width
                  textFormat: Text.PlainText
                  text: String(modelData)
                  color: root.logLineColor(modelData)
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
  }
}
