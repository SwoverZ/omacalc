import QtQuick

// Small vector-ish icons drawn from primitives so the interface does not
// depend on a particular glyph font. "check", "fx" and "convert" are text
// because those shapes read better that way at this size.
Item {
    id: root
    property string name: ""
    property color color: "#eeeeee"
    property real size: 20
    width: size
    height: size

    Rectangle {
        visible: root.name === "clock"
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: Math.max(1, root.size * 0.07)
        border.color: root.color
    }
    Rectangle {
        visible: root.name === "clock"
        x: root.size / 2 - width / 2
        y: root.size * 0.22
        width: Math.max(1.5, root.size * 0.07)
        height: root.size * 0.3
        color: root.color
    }
    Rectangle {
        visible: root.name === "clock"
        x: root.size / 2
        y: root.size / 2 - height / 2
        width: root.size * 0.24
        height: Math.max(1.5, root.size * 0.07)
        color: root.color
    }

    Grid {
        visible: root.name === "grid"
        anchors.centerIn: parent
        rows: 3
        columns: 3
        spacing: Math.max(2, root.size * 0.14)
        Repeater {
            model: 9
            Rectangle {
                width: Math.max(2, root.size * 0.16)
                height: width
                color: root.color
            }
        }
    }

    Text {
        visible: root.name === "fx"
        anchors.centerIn: parent
        text: "fx"
        color: root.color
        font.family: "iA Writer Mono S"
        font.italic: true
        font.pixelSize: root.size * 0.78
    }

    Text {
        visible: root.name === "convert"
        anchors.centerIn: parent
        text: "\u2191\u2193"
        color: root.color
        font.family: "Liberation Sans"
        font.pixelSize: root.size * 0.82
    }

    Text {
        visible: root.name === "check"
        anchors.centerIn: parent
        text: "\u2713"
        color: root.color
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: root.size * 0.92
    }

    Canvas {
        visible: root.name === "search"
        anchors.fill: parent
        onPaint: {
            var context = getContext("2d");
            context.reset();
            context.strokeStyle = String(root.color);
            context.lineWidth = Math.max(1.2, root.size * 0.09);
            context.lineCap = "round";
            var cx = root.size * 0.4;
            var cy = root.size * 0.4;
            var radius = root.size * 0.26;
            context.beginPath();
            context.arc(cx, cy, radius, 0, Math.PI * 2);
            context.stroke();
            context.beginPath();
            context.moveTo(cx + radius * 0.72, cy + radius * 0.72);
            context.lineTo(root.size * 0.86, root.size * 0.86);
            context.stroke();
        }
        Connections {
            target: root
            function onColorChanged() { requestPaint(); }
            function onWidthChanged() { requestPaint(); }
            function onHeightChanged() { requestPaint(); }
        }
    }
}
