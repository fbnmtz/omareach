import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "views"

BarWidget {
  id: root
  moduleName: "omareach"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property int currentTab: 0
  property bool servicesOpen: false
  property bool logsOpen: false
  readonly property bool subViewOpen: servicesOpen || logsOpen
  property bool dashboardExpanded: true
  readonly property var reachService: root.bar && root.bar.shell ? root.bar.shell.serviceFor("omareach") : null
  property bool fallbackPaused: false
  property bool fallbackBusy: false
  readonly property bool masterPaused: reachService ? reachService.masterPaused : fallbackPaused
  readonly property bool masterBusy: reachService ? reachService.busy : fallbackBusy
  readonly property bool masterEnabled: !masterPaused
  property string logServiceId: "ssh"
  property string logFilter: "all"
  property string logText: ""
  property var logLines: []
  property bool logLoading: false
  property bool logCopied: false
  property string v2ServiceId: "ssh"
  readonly property var v2Ranges: ["1h", "6h", "12h", "24h", "7d", "30d", "6m", "1y"]
  property string v2Range: "12h"
  property var v2Details: ({})
  property bool v2Loading: false
  property bool pendingDetailsRefresh: false
  property int detailsPollTick: 0
  readonly property var visibleLogLines: root.filteredLogLines()
  property int activeCount: 0
  property bool checking: false
  property bool statsChecking: false
  property var statusMap: ({})
  property var statsMap: ({})
  function scriptPath(name) {
    return Qt.resolvedUrl("scripts/" + name).toString().replace(/^file:\/\//, "")
  }
  readonly property string checkScript: scriptPath("check.sh")
  readonly property string statsScript: scriptPath("stats.sh")
  readonly property string logsScript: scriptPath("logs.sh")
  readonly property string logsFullScript: scriptPath("logs-full.sh")
  readonly property string serviceControlScript: scriptPath("service-control.sh")
  readonly property string detailsScript: scriptPath("details.sh")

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
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("tailscale-config.sh")],
      openCmd: ["xdg-open", "https://login.tailscale.com/admin/machines"]
    },
    {
      id: "wayvnc",
      icon: "󰢹",
      labelKey: "service.vnc",
      unit: "omareach-wayvnc.service",
      kind: "user-transient",
      noteKey: "note.vnc",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "wayvnc"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("vnc-config.sh")]
    },
    {
      id: "rdp",
      icon: "󰟀",
      labelKey: "service.rdp",
      unit: "xrdp.service",
      kind: "system",
      noteKey: "note.rdp",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "aur", "add", "xrdp"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("rdp-config.sh")]
    },
    {
      id: "rustdesk",
      icon: "󰍹",
      labelKey: "service.rustdesk",
      unit: "rustdesk.service",
      kind: "system-or-process",
      noteKey: "note.rustdesk",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "rustdesk"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("rustdesk-config.sh")],
      openCmd: ["bash", root.scriptPath("rustdesk-config.sh")]
    },
    {
      id: "sunshine",
      icon: "󰄙",
      labelKey: "service.sunshine",
      unit: "omareach-sunshine.service",
      kind: "user-transient",
      noteKey: "note.sunshine",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "sunshine"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("sunshine-config.sh")],
      openCmd: ["xdg-open", "https://localhost:47990"]
    },
    {
      id: "gliff",
      icon: "󰍹",
      labelKey: "service.gliff",
      unit: "sshd.service",
      kind: "ssh-session",
      noteKey: "note.gliff",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy", "pkg", "add", "gliff"],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("gliff-config.sh")],
      openCmd: ["bash", root.scriptPath("gliff-config.sh"), "--open"]
    },
    {
      id: "hypr-rdp",
      icon: "󰟀",
      labelKey: "service.hyprRdp",
      unit: "omareach-hypr-rdp.service",
      kind: "user-transient",
      noteKey: "note.hyprRdp",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("hypr-rdp-install.sh")],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("hypr-rdp-config.sh")]
    },
    {
      id: "tunnel",
      icon: "󰒍",
      labelKey: "service.tunnel",
      unit: "cloudflared.service",
      kind: "system",
      noteKey: "note.tunnel",
      installCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("tunnel-install.sh")],
      setupCmd: ["omarchy-launch-floating-terminal-with-presentation", "bash", root.scriptPath("tunnel-config.sh")]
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

  function isLoginLine(line) {
    var t = String(line).toLowerCase()
    if (t.indexOf("failed") !== -1 || t.indexOf("error") !== -1 || t.indexOf("invalid") !== -1 || t.indexOf("denied") !== -1 || t.indexOf("needslogin") !== -1)
      return false
    return t.indexOf("accepted ") !== -1
      || t.indexOf("ssh login:") !== -1
      || t.indexOf("access granted") !== -1
      || t.indexOf("session opened for user") !== -1
      || t.indexOf("login successful") !== -1
      || t.indexOf("new connection") !== -1
      || t.indexOf("new client connected") !== -1
      || t.indexOf("client connected") !== -1
      || t.indexOf("logged in") !== -1
      || t.indexOf("authenticated") !== -1
  }

  function logLevel(line) {
    var t = String(line).toLowerCase()
    if (t.indexOf("error") !== -1 || t.indexOf("failed") !== -1 || t.indexOf("fatal") !== -1 || t.indexOf("critical") !== -1 || t.indexOf("denied") !== -1)
      return "error"
    if (t.indexOf("warn") !== -1 || t.indexOf("timeout") !== -1)
      return "warn"
    if (t.indexOf("start") !== -1 || t.indexOf("active") !== -1 || t.indexOf("listening") !== -1 || t.indexOf("connected") !== -1 || t.indexOf("accepted") !== -1)
      return "ok"
    if (t.indexOf("stop") !== -1 || t.indexOf("inactive") !== -1 || t.indexOf("disabled") !== -1)
      return "muted"
    return "normal"
  }

  function logLineColor(line) {
    if (root.isLoginLine(line)) return "#7ee787"
    var lvl = root.logLevel(line)
    if (lvl === "error") return "#ff6b6b"
    if (lvl === "warn") return "#f2cc60"
    if (lvl === "ok") return "#7ee787"
    if (lvl === "muted") return Qt.alpha(Commons.Color.popups.text, 0.65)
    return Qt.alpha(Commons.Color.popups.text, 0.85)
  }

  function filteredLogLines() {
    if (root.logFilter === "all") return root.logLines
    var out = []
    for (var i = 0; i < root.logLines.length; i++) {
      var line = root.logLines[i]
      if (root.logFilter === "login") {
        if (root.isLoginLine(line)) out.push(line)
      } else if (root.logLevel(line) === root.logFilter) {
        out.push(line)
      }
    }
    return out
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

  function copyLogs(linesOverride) {
    var lines = linesOverride || root.filteredLogLines()
    if (!lines || lines.length === 0) return
    Quickshell.execDetached(["wl-copy", lines.join("\n")])
    root.logCopied = true
    logCopiedTimer.restart()
  }

  function refreshLogs() {
    if (logProc.running) return
    root.logLoading = true
    root.logText = ""
    root.logLines = []
    logProc.command = ["bash", root.logsScript, root.logServiceId, "200"]
    logProc.running = true
  }

  function openFullLog() {
    root.runDetached(["omarchy-launch-floating-terminal-with-presentation", "bash", root.logsFullScript, root.logServiceId])
  }

  function cycleV2Range() {
    var idx = root.v2Ranges.indexOf(root.v2Range)
    root.v2Range = root.v2Ranges[(idx + 1) % root.v2Ranges.length]
    root.refreshDetails()
  }

  function refreshDetails() {
    if (detailsProc.running) {
      root.pendingDetailsRefresh = true
      return
    }
    root.pendingDetailsRefresh = false
    root.v2Loading = true
    detailsProc.command = ["bash", root.detailsScript, root.v2ServiceId, root.v2Range]
    detailsProc.running = true
  }

  function updateDetails(raw) {
    try {
      root.v2Details = JSON.parse(raw)
    } catch (e) {
    }
  }

  function v2ServiceObj() {
    for (var i = 0; i < root.services.length; i++) {
      if (root.services[i].id === root.v2ServiceId) return root.services[i]
    }
    return root.services[0]
  }

  onServicesOpenChanged: if (root.servicesOpen) root.refresh()
  onLogsOpenChanged: if (root.logsOpen) root.refreshLogs()
  onV2ServiceIdChanged: if (!root.subViewOpen) root.refreshDetails()
  onLogServiceIdChanged: if (root.logsOpen) root.refreshLogs()
  onPopupOpenChanged: {
    if (root.popupOpen) {
      if (root.reachService) root.reachService.syncPowerState()
      if (!root.subViewOpen) root.refreshDetails()
    }
    refreshTimer.restart()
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

  function toggleMaster() {
    var enable = !root.masterEnabled
    if (root.reachService) {
      root.reachService.setMasterEnabled(enable)
    } else if (!fallbackPowerProc.running) {
      root.fallbackBusy = true
      root.fallbackPaused = !enable
      fallbackPowerProc.command = ["bash", root.scriptPath("power-control.sh"), enable ? "on" : "off"]
      fallbackPowerProc.running = true
    }
    root.refreshLater()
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
    if (root.reachService) {
      root.reachService.controlService(svc.id, action)
    } else {
      runDetached(["bash", root.serviceControlScript, svc.id, action])
    }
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
    var action = enabling ? "enable" : "disable"
    if (root.reachService) {
      root.reachService.controlService(svc.id, action)
    } else {
      runDetached(["bash", root.serviceControlScript, svc.id, action])
    }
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

  Component.onCompleted: {
    refresh()
    refreshDetails()
  }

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
    command: ["true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateLogLines(text)
    }
    onExited: function() { root.logLoading = false }
  }

  Connections {
    target: root.reachService
    function onStateUpdated() { root.refresh() }
  }

  Process {
    id: fallbackPowerProc
    command: ["true"]
    onExited: function() {
      root.fallbackBusy = false
      root.refresh()
    }
  }

  Process {
    id: detailsProc
    command: ["true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateDetails(text)
    }
    onExited: function() {
      root.v2Loading = false
      if (root.pendingDetailsRefresh) root.refreshDetails()
    }
  }

  Timer {
    id: refreshTimer
    interval: (root.popupOpen && !root.subViewOpen) ? 3000 : 60000
    running: true
    repeat: true
    onTriggered: {
      root.refresh()
      if (root.popupOpen && !root.subViewOpen) {
        var longRange = (root.v2Range === "7d" || root.v2Range === "30d" || root.v2Range === "6m" || root.v2Range === "1y")
        root.detailsPollTick = (root.detailsPollTick + 1) % 10
        if (!longRange || root.detailsPollTick === 0) root.refreshDetails()
      }
    }
  }

  Timer {
    id: refreshLaterTimer
    interval: 1500
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    id: logCopiedTimer
    interval: 1500
    repeat: false
    onTriggered: root.logCopied = false
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰢹"
    active: false
    useActiveColor: false
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.refresh()
        if (!root.subViewOpen) root.refreshDetails()
        if (root.logsOpen) root.refreshLogs()
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) {
          root.refresh()
          if (!root.subViewOpen) root.refreshDetails()
          if (root.logsOpen) root.refreshLogs()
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
    contentWidth: popup.fittedContentWidth(Style.space(820))
    contentHeight: popup.fittedContentHeight(contentColumn.implicitHeight)

    Column {
      id: contentColumn
      width: parent.width
      spacing: Style.space(12)

      PanelHero {
        id: hero
        width: parent.width
        title: strings.t("title")
        meta: strings.t("subtitle")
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
          RowLayout {
            spacing: Style.space(6)

            PanelActionButton {
              iconText: "󰌱"
              tooltipText: strings.t("tab.logs")
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              fontSize: Style.font.subtitle * 1.3
              Layout.alignment: Qt.AlignVCenter
              onClicked: {
                root.logsOpen = !root.logsOpen
                if (root.logsOpen) root.servicesOpen = false
              }
            }

            PanelActionButton {
              iconText: "󰒓"
              tooltipText: strings.t("tab.config")
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              fontSize: Style.font.subtitle * 1.3
              Layout.alignment: Qt.AlignVCenter
              onClicked: {
                root.servicesOpen = !root.servicesOpen
                if (root.servicesOpen) root.logsOpen = false
              }
            }

            PanelActionButton {
              iconText: "󰑐"
              tooltipText: strings.t("refresh")
              foreground: Commons.Color.popups.text
              fontFamily: Style.font.family
              fontSize: Style.font.subtitle * 1.3
              Layout.alignment: Qt.AlignVCenter
              onClicked: {
                root.refresh()
                if (!root.subViewOpen) root.refreshDetails()
                if (root.logsOpen) root.refreshLogs()
              }
            }

            ToggleSwitch {
              id: masterSwitch
              checked: root.masterEnabled
              busy: root.masterBusy
              foreground: Commons.Color.popups.text
              Layout.alignment: Qt.AlignVCenter
              onToggled: root.toggleMaster()

              PanelToolTip {
                visible: masterSwitch.containsMouse
                text: root.masterEnabled ? strings.t("master.disable") : strings.t("master.enable")
                fontFamily: Style.font.family
              }
            }
          }
        }
      }

      PanelSeparator {
        foreground: Commons.Color.popups.text
      }

      RowLayout {
        visible: root.subViewOpen
        width: parent.width
        spacing: Style.space(8)

        Button {
          text: "← " + strings.t("back")
          fontSize: Style.font.bodySmall
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          bordered: true
          onClicked: {
            root.servicesOpen = false
            root.logsOpen = false
          }
        }

        Text {
          textFormat: Text.PlainText
          text: root.logsOpen ? strings.t("tab.logs") : strings.t("tab.config")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          Layout.fillWidth: true
          elide: Text.ElideRight
        }
      }

      /*
      // Dashboard v1 tab switcher disabled (Dashboard v2 is now the main view).
      Row {
        id: tabRow
        visible: !root.subViewOpen
        width: parent.width
        spacing: Style.space(6)
        readonly property real cellWidth: (width - spacing) / 2

        Repeater {
          model: [
            { index: 0, label: strings.t("tab.dashboard") },
            { index: 1, label: strings.t("tab.dashboardV2") }
          ]
          delegate: Button {
            required property var modelData
            width: tabRow.cellWidth
            text: modelData.label
            fontSize: Style.font.bodySmall
            foreground: Commons.Color.popups.text
            fontFamily: Style.font.family
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
            bordered: true
            active: root.currentTab === modelData.index
            onClicked: root.currentTab = modelData.index
          }
        }
      }

      DashboardOldView {
        visible: !root.subViewOpen && root.currentTab === 0
        width: parent.width
        root: root
        strings: strings
      }
      */

      DashboardView {
        visible: !root.subViewOpen
        width: parent.width
        root: root
        strings: strings
      }

      ServicesView {
        visible: root.servicesOpen
        width: parent.width
        root: root
        strings: strings
      }

      LogsView {
        visible: root.logsOpen
        width: parent.width
        root: root
        strings: strings
      }
    }
  }
}
