import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// CPU and memory in one compact bar meter.
//
// /proc/stat, /proc/meminfo, /proc/loadavg and /proc/uptime are read in a
// single cat per sample. CPU usage is the busy share between two /proc/stat
// snapshots; memory follows `free`'s used figure (total minus MemAvailable).
BarWidget {
  id: root
  moduleName: "mush.vitals"

  // A speedometer for CPU and a microchip for memory: simple, distinct shapes
  // that stay legible at the bar's icon size. OpticalGlyph paints them at the
  // same optical size and crispness as the built-in bar icons.
  readonly property string cpuGlyph: "\u{F04C5}"
  readonly property string ramGlyph: "\u{F2DB}"

  readonly property int sampleSeconds: Math.max(1, Math.min(60, Math.round(Number(setting("interval", 2)) || 2)))
  readonly property int sampleInterval: sampleSeconds * 1000
  // Not readonly so `omarchy agent look plugin . --set warnPercent=1` can
  // preview the alert state.
  property int warnPercent: Math.max(1, Math.min(100, Math.round(Number(setting("warnPercent", 90)) || 90)))
  readonly property int maxHistory: 60
  readonly property real meterWidth: Style.space(46)

  property int cpuPercent: -1
  property int ramPercent: -1
  property int coreCount: 0
  property int totalKb: 0
  property int availableKb: 0
  property int usedKb: 0
  property int swapTotalKb: 0
  property int swapUsedKb: 0
  property var loadAvg: []
  property real uptimeSeconds: 0
  property var cpuHistory: []
  property var ramHistory: []
  property var previousCpu: null
  property bool quickPolled: false
  property bool popupOpen: false

  readonly property bool cpuReady: cpuPercent >= 0
  readonly property bool ramReady: ramPercent >= 0 && totalKb > 0
  readonly property bool cpuUrgent: cpuReady && cpuPercent >= warnPercent
  readonly property bool ramUrgent: ramReady && ramPercent >= warnPercent
  readonly property real cpuFraction: cpuReady ? cpuPercent / 100 : 0
  readonly property real ramFraction: ramReady ? ramPercent / 100 : 0

  readonly property string cpuValue: Model.percentLabel(cpuPercent, Commons.I18n.formatNumber)
  readonly property string ramValue: Model.percentLabel(ramReady ? ramPercent : -1, Commons.I18n.formatNumber)
  // The bar carries bare numbers; the popup and tooltip keep the % sign.
  readonly property string cpuBarValue: Model.percentValue(cpuPercent, Commons.I18n.formatNumber)
  readonly property string ramBarValue: Model.percentValue(ramReady ? ramPercent : -1, Commons.I18n.formatNumber)

  readonly property string tooltipText: {
    var lines = []
    var f = Commons.I18n.formatNumber
    var cores = root.coreCount
    if (cores > 0) {
      lines.push(strings.tn("tooltip.cpu", cores).arg(root.cpuValue).arg(f(cores)))
    } else {
      lines.push(strings.t("tooltip.cpuOnly").arg(root.cpuValue))
    }
    if (root.loadAvg.length >= 3) {
      lines.push(strings.t("tooltip.load").arg(f(root.loadAvg[0], 2)).arg(f(root.loadAvg[1], 2)).arg(f(root.loadAvg[2], 2)))
    }
    if (root.ramReady) {
      lines.push(strings.t("tooltip.ram").arg(root.ramValue).arg(Model.formatPairKib(root.usedKb, root.totalKb, f)))
    }
    if (root.swapTotalKb > 0) {
      lines.push(strings.t("tooltip.swap").arg(Model.formatPairKib(root.swapUsedKb, root.swapTotalKb, f)))
    }
    lines.push(strings.t("tooltip.hint"))
    return lines.join("\n")
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function applySample(raw) {
    var sample = Model.parseSample(raw)

    if (sample.cpuTotal > 0) {
      var snapshot = { total: sample.cpuTotal, idle: sample.cpuIdle }
      if (root.previousCpu) {
        var pct = Model.cpuPercent(root.previousCpu, snapshot)
        if (pct >= 0) {
          root.cpuPercent = pct
          root.cpuHistory = Model.appendHistory(root.cpuHistory, pct, root.maxHistory)
        }
      }
      root.previousCpu = snapshot
    }
    root.coreCount = sample.cores

    if (sample.memTotalKb > 0) {
      root.ramPercent = sample.memPercent
      root.totalKb = sample.memTotalKb
      root.availableKb = sample.memAvailableKb
      root.usedKb = sample.memUsedKb
      root.ramHistory = Model.appendHistory(root.ramHistory, sample.memPercent, root.maxHistory)
    }
    root.swapTotalKb = sample.swapTotalKb
    root.swapUsedKb = sample.swapUsedKb
    if (sample.loadAvg.length >= 3) root.loadAvg = sample.loadAvg
    if (sample.uptimeSeconds > 0) root.uptimeSeconds = sample.uptimeSeconds

    // The first sample only establishes the CPU baseline. A quick second
    // sample gives the bar a real reading right away instead of a dash for
    // a whole interval.
    if (!root.quickPolled && root.previousCpu) {
      root.quickPolled = true
      quickTimer.restart()
    }
  }

  function poll() {
    if (sampler.running) return
    sampler.running = true
  }

  function openMonitor() {
    if (root.bar) root.bar.run("omarchy-launch-or-focus-tui btop")
  }

  function close() {
    popupOpen = false
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Process {
    id: sampler
    command: ["cat", "/proc/stat", "/proc/meminfo", "/proc/loadavg", "/proc/uptime"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySample(text)
    }
  }

  Timer {
    id: sampleTimer
    interval: root.sampleInterval
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.poll()
  }

  Timer {
    id: quickTimer
    interval: 350
    repeat: false
    onTriggered: root.poll()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : horizontalRow.implicitWidth + scaledHorizontalMargin * 2
    fixedHeight: root.vertical ? verticalRow.implicitHeight + scaledVerticalPadding * 2 : -1
    horizontalMargin: 7
    verticalPadding: 7
    tooltipText: root.tooltipText

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.openMonitor()
      else if (mouseButton === Qt.MiddleButton) root.poll()
      else root.popupOpen = !root.popupOpen
    }
  }

  // Horizontal bar: two slim meters side by side, with a hairline divider.
  Row {
    id: horizontalRow
    visible: !root.vertical
    anchors.centerIn: parent
    spacing: Style.space(6)

    Column {
      id: cpuColumn
      spacing: Style.space(2)

      Item {
        width: root.meterWidth
        height: Math.max(cpuIcon.implicitHeight, cpuText.implicitHeight)

        OpticalGlyph {
          id: cpuIcon
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: Style.bar.iconSize
          height: Style.bar.iconSize
          text: root.cpuGlyph
          fontFamily: button.fontFamily
          fontSize: button.fontSize
          paintedSize: Style.bar.iconSize
          color: root.cpuUrgent ? button.activeColor : button.foreground
        }

        Text {
          id: cpuText
          anchors.left: cpuIcon.right
          anchors.leftMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.cpuBarValue
          color: root.cpuUrgent ? button.activeColor : button.foreground
          font.family: button.fontFamily
          font.pixelSize: Style.font.body
          renderType: Text.NativeRendering

          Behavior on color {
            ColorAnimation { duration: Style.duration(160) }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: Math.max(2, Style.space(2))
        radius: height / 2
        color: Util.alpha(button.foreground, 0.14)

        Rectangle {
          width: parent.width * root.cpuFraction
          height: parent.height
          radius: parent.radius
          color: root.cpuUrgent ? button.activeColor : Commons.Color.accent

          Behavior on width {
            NumberAnimation {
              duration: Style.duration(220)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }
          Behavior on color {
            ColorAnimation { duration: Style.duration(160) }
          }
        }
      }
    }

    Item {
      width: 1
      height: cpuColumn.implicitHeight

      Rectangle {
        anchors.centerIn: parent
        width: 1
        height: Style.space(16)
        color: Util.alpha(button.foreground, 0.16)
      }
    }

    Column {
      spacing: Style.space(2)

      Item {
        width: root.meterWidth
        height: Math.max(ramIcon.implicitHeight, ramText.implicitHeight)

        OpticalGlyph {
          id: ramIcon
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: Style.bar.iconSize
          height: Style.bar.iconSize
          text: root.ramGlyph
          fontFamily: button.fontFamily
          fontSize: button.fontSize
          paintedSize: Style.bar.iconSize
          color: root.ramUrgent ? button.activeColor : button.foreground
        }

        Text {
          id: ramText
          anchors.left: ramIcon.right
          anchors.leftMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.ramBarValue
          color: root.ramUrgent ? button.activeColor : button.foreground
          font.family: button.fontFamily
          font.pixelSize: Style.font.body
          renderType: Text.NativeRendering

          Behavior on color {
            ColorAnimation { duration: Style.duration(160) }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: Math.max(2, Style.space(2))
        radius: height / 2
        color: Util.alpha(button.foreground, 0.14)

        Rectangle {
          width: parent.width * root.ramFraction
          height: parent.height
          radius: parent.radius
          color: root.ramUrgent ? button.activeColor : Commons.Color.accent

          Behavior on width {
            NumberAnimation {
              duration: Style.duration(220)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }
          Behavior on color {
            ColorAnimation { duration: Style.duration(160) }
          }
        }
      }
    }
  }

  // Vertical bar: just the two chips with micro meters underneath.
  Row {
    id: verticalRow
    visible: root.vertical
    anchors.centerIn: parent
    spacing: Style.space(2)

    Column {
      width: Math.max(Style.space(12), Style.bar.iconSize)
      spacing: Style.space(1)

      OpticalGlyph {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Style.bar.iconSize
        height: Style.bar.iconSize
        text: root.cpuGlyph
        fontFamily: button.fontFamily
        fontSize: button.fontSize
        paintedSize: Style.bar.iconSize
        color: root.cpuUrgent ? button.activeColor : button.foreground
      }

      Rectangle {
        width: parent.width
        height: Math.max(2, Style.space(2))
        radius: height / 2
        color: Util.alpha(button.foreground, 0.14)

        Rectangle {
          width: parent.width * root.cpuFraction
          height: parent.height
          radius: parent.radius
          color: root.cpuUrgent ? button.activeColor : Commons.Color.accent
        }
      }
    }

    Column {
      width: Math.max(Style.space(12), Style.bar.iconSize)
      spacing: Style.space(1)

      OpticalGlyph {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Style.bar.iconSize
        height: Style.bar.iconSize
        text: root.ramGlyph
        fontFamily: button.fontFamily
        fontSize: button.fontSize
        paintedSize: Style.bar.iconSize
        color: root.ramUrgent ? button.activeColor : button.foreground
      }

      Rectangle {
        width: parent.width
        height: Math.max(2, Style.space(2))
        radius: height / 2
        color: Util.alpha(button.foreground, 0.14)

        Rectangle {
          width: parent.width * root.ramFraction
          height: parent.height
          radius: parent.radius
          color: root.ramUrgent ? button.activeColor : Commons.Color.accent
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
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(detailCard.implicitHeight)

    DetailCard {
      id: detailCard
      width: parent.width
      cpuValue: root.cpuValue
      ramValue: root.ramValue
      cpuFraction: root.cpuFraction
      ramFraction: root.ramFraction
      cpuUrgent: root.cpuUrgent
      ramUrgent: root.ramUrgent
      cpuHistory: root.cpuHistory
      ramHistory: root.ramHistory
      coreCount: root.coreCount
      uptimeSeconds: root.uptimeSeconds
      usedKb: root.usedKb
      totalKb: root.totalKb
      swapUsedKb: root.swapUsedKb
      swapTotalKb: root.swapTotalKb
      loadAvg: root.loadAvg
      historySeconds: root.maxHistory * root.sampleSeconds
    }
  }
}
