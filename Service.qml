import QtQuick
import Quickshell
import Quickshell.Io

// Coordinates OmaReach remote access service execution and master power state.
Item {
  id: root

  readonly property string pluginDir:
    decodeURIComponent(Qt.resolvedUrl(".").toString())
      .replace(/^file:\/\//, "").replace(/\/$/, "")
  function scriptPath(name) { return pluginDir + "/scripts/" + name }

  property bool masterPaused: false
  property var pausedServices: []
  property bool busy: false

  signal stateUpdated()

  Component.onCompleted: syncPowerState()

  function syncPowerState() {
    if (powerStatusProc.running) return
    powerStatusProc.command = ["bash", scriptPath("power-control.sh"), "status"]
    powerStatusProc.running = true
  }

  function applyPowerStatus(raw) {
    try {
      var obj = JSON.parse(String(raw || ""))
      root.masterPaused = obj.paused === true
      root.pausedServices = Array.isArray(obj.services) ? obj.services : []
    } catch (e) {
      root.masterPaused = false
      root.pausedServices = []
    }
    root.stateUpdated()
  }

  function setMasterEnabled(enabled) {
    if (powerControlProc.running) return
    root.busy = true
    root.masterPaused = !enabled
    powerControlProc.command = ["bash", scriptPath("power-control.sh"), enabled ? "on" : "off"]
    powerControlProc.running = true
  }

  function controlService(serviceId, action) {
    Quickshell.execDetached(["bash", scriptPath("service-control.sh"), serviceId, action])
  }

  Process {
    id: powerStatusProc
    command: ["true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyPowerStatus(text)
    }
  }

  Process {
    id: powerControlProc
    command: ["true"]
    onExited: function() {
      root.busy = false
      root.syncPowerState()
    }
  }
}
