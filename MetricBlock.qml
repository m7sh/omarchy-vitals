import QtQuick
import qs.Commons
import qs.Commons as Commons

// One metric section in the Vitals popup: label and figures, a slim meter,
// and the recent history chart.
Column {
  id: root

  property string iconText: ""
  property string label: ""
  property string detail: ""
  property string percentText: "--"
  property real fraction: 0
  property bool urgent: false
  property var history: []
  property string historyLabel: ""
  property string nowLabel: ""
  property color textColor: Commons.Color.popups.text
  property color accentColor: Commons.Color.accent
  property color urgentColor: Commons.Color.urgent

  readonly property color fillColor: root.urgent ? root.urgentColor : root.accentColor
  readonly property real clampedFraction: Math.max(0, Math.min(1, root.fraction))

  spacing: Style.space(6)

  Item {
    width: parent.width
    height: Math.max(headerRow.implicitHeight, valueText.implicitHeight)

    Row {
      id: headerRow
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)

      Text {
        textFormat: Text.PlainText
        text: root.iconText
        color: root.urgent ? root.urgentColor : Util.alpha(root.textColor, 0.62)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
      }

      Text {
        textFormat: Text.PlainText
        text: root.label
        color: Util.alpha(root.textColor, 0.78)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 0.5
        renderType: Text.NativeRendering
      }

      Text {
        textFormat: Text.PlainText
        visible: text !== ""
        text: root.detail
        color: Util.alpha(root.textColor, 0.46)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
      }
    }

    Text {
      id: valueText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.percentText
      color: root.urgent ? root.urgentColor : root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
      renderType: Text.NativeRendering

      Behavior on color {
        ColorAnimation { duration: Style.duration(160) }
      }
    }
  }

  Rectangle {
    width: parent.width
    height: Style.space(3)
    radius: height / 2
    color: Util.alpha(root.textColor, 0.11)

    Rectangle {
      width: parent.width * root.clampedFraction
      height: parent.height
      radius: parent.radius
      color: root.fillColor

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

  Sparkline {
    width: parent.width
    height: Style.space(46)
    values: root.history
    lineColor: root.fillColor
    fillColor: root.fillColor
  }

  Item {
    width: parent.width
    height: Math.max(historyText.implicitHeight, nowText.implicitHeight)

    Text {
      id: historyText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.historyLabel
      color: Util.alpha(root.textColor, 0.42)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      renderType: Text.NativeRendering
    }

    Text {
      id: nowText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.nowLabel
      color: Util.alpha(root.textColor, 0.42)
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      renderType: Text.NativeRendering
    }
  }
}
