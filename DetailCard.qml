import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// The Vitals detail card shown inside the PopupCard: CPU and memory sections
// with history charts, then load average and swap.
Column {
  id: root

  property string cpuValue: "--"
  property string ramValue: "--"
  property real cpuFraction: 0
  property real ramFraction: 0
  property bool cpuUrgent: false
  property bool ramUrgent: false
  property var cpuHistory: []
  property var ramHistory: []
  property int coreCount: 0
  property real uptimeSeconds: 0
  property int usedKb: 0
  property int totalKb: 0
  property int swapUsedKb: 0
  property int swapTotalKb: 0
  property var loadAvg: []
  property int historySeconds: 120

  readonly property var f: Commons.I18n.formatNumber
  readonly property string uptimeLabel: uptimeSeconds > 0
    ? strings.t("popup.uptime").arg(Model.formatUptime(uptimeSeconds, f))
    : ""
  readonly property string ramDetail: totalKb > 0
    ? Model.formatPairKib(usedKb, totalKb, f)
    : ""
  readonly property string loadLabel: loadAvg.length >= 3
    ? strings.t("popup.loadValue")
        .arg(f(loadAvg[0], 2))
        .arg(f(loadAvg[1], 2))
        .arg(f(loadAvg[2], 2))
    : "--"
  readonly property string swapLabel: swapTotalKb > 0
    ? Model.formatPairKib(swapUsedKb, swapTotalKb, f)
    : "--"
  readonly property string historyLabel: strings.t("popup.history").arg(Model.formatSpan(historySeconds, f))

  spacing: Style.space(10)

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Item {
    width: parent.width
    height: Math.max(titleText.implicitHeight, uptimeText.implicitHeight)

    Text {
      id: titleText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: strings.t("popup.title")
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
      renderType: Text.NativeRendering
    }

    Text {
      id: uptimeText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      visible: text !== ""
      text: root.uptimeLabel
      color: Util.alpha(Commons.Color.popups.text, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      renderType: Text.NativeRendering
    }
  }

  MetricBlock {
    width: parent.width
    iconText: "\u{F04C5}"
    label: strings.t("popup.cpu")
    detail: root.coreCount > 0
      ? strings.tn("popup.cores", root.coreCount).arg(root.f(root.coreCount))
      : ""
    percentText: root.cpuValue
    fraction: root.cpuFraction
    urgent: root.cpuUrgent
    history: root.cpuHistory
    historyLabel: root.historyLabel
    nowLabel: strings.t("popup.now")
    textColor: Commons.Color.popups.text
    accentColor: Commons.Color.accent
    urgentColor: Commons.Color.urgent
  }

  MetricBlock {
    width: parent.width
    iconText: "\u{F2DB}"
    label: strings.t("popup.memory")
    detail: root.ramDetail
    percentText: root.ramValue
    fraction: root.ramFraction
    urgent: root.ramUrgent
    history: root.ramHistory
    historyLabel: root.historyLabel
    nowLabel: strings.t("popup.now")
    textColor: Commons.Color.popups.text
    accentColor: Commons.Color.accent
    urgentColor: Commons.Color.urgent
  }

  PanelSeparator {
    foreground: Commons.Color.popups.text
    strength: 0.1
  }

  Item {
    width: parent.width
    height: Math.max(loadTitle.implicitHeight, loadValue.implicitHeight)

    Text {
      id: loadTitle
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: strings.t("popup.load")
      color: Util.alpha(Commons.Color.popups.text, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      renderType: Text.NativeRendering
    }

    Text {
      id: loadValue
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.loadLabel
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      renderType: Text.NativeRendering
    }
  }

  Item {
    width: parent.width
    height: Math.max(swapTitle.implicitHeight, swapValue.implicitHeight)
    visible: root.swapTotalKb > 0

    Text {
      id: swapTitle
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: strings.t("popup.swap")
      color: Util.alpha(Commons.Color.popups.text, 0.55)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      renderType: Text.NativeRendering
    }

    Text {
      id: swapValue
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.swapLabel
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      renderType: Text.NativeRendering
    }
  }
}
