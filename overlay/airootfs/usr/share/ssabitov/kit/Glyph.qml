// Значок из набора Ic
import QtQuick

Text {
    property string name: ""
    property int size: 16
    text: Ic.c(name)
    font.family: Ic.family
    font.pixelSize: size
    color: Theme.fg
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
