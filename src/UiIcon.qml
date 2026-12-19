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
        visible: root.name === "back"
        anchors.fill: parent
        onPaint: {
            var context = getContext("2d");
            context.reset();
            context.strokeStyle = String(root.color);
            context.lineWidth = Math.max(1.4, root.size * 0.1);
            context.lineCap = "round";
            context.lineJoin = "round";
            context.beginPath();
            context.moveTo(root.size * 0.84, root.size * 0.5);
            context.lineTo(root.size * 0.3, root.size * 0.5);
            context.moveTo(root.size * 0.54, root.size * 0.26);
            context.lineTo(root.size * 0.28, root.size * 0.5);
            context.lineTo(root.size * 0.54, root.size * 0.74);
            context.stroke();
        }
        Connections {
            target: root
            function onColorChanged() { requestPaint(); }
            function onWidthChanged() { requestPaint(); }
            function onHeightChanged() { requestPaint(); }
        }
    }

    Canvas {
        visible: root.name === "trash"
        anchors.fill: parent
        onPaint: {
            var context = getContext("2d");
            context.reset();
            context.strokeStyle = String(root.color);
            context.lineWidth = Math.max(1.2, root.size * 0.09);
            context.lineCap = "round";
            context.lineJoin = "round";
            context.beginPath();
            context.moveTo(root.size * 0.18, root.size * 0.3);
            context.lineTo(root.size * 0.82, root.size * 0.3);
            context.moveTo(root.size * 0.42, root.size * 0.3);
            context.lineTo(root.size * 0.44, root.size * 0.19);
            context.lineTo(root.size * 0.56, root.size * 0.19);
            context.lineTo(root.size * 0.58, root.size * 0.3);
            context.moveTo(root.size * 0.27, root.size * 0.4);
            context.lineTo(root.size * 0.32, root.size * 0.84);
            context.lineTo(root.size * 0.68, root.size * 0.84);
            context.lineTo(root.size * 0.73, root.size * 0.4);
            context.moveTo(root.size * 0.43, root.size * 0.52);
            context.lineTo(root.size * 0.43, root.size * 0.72);
            context.moveTo(root.size * 0.57, root.size * 0.52);
            context.lineTo(root.size * 0.57, root.size * 0.72);
            context.stroke();
        }
        Connections {
            target: root
            function onColorChanged() { requestPaint(); }
            function onWidthChanged() { requestPaint(); }
            function onHeightChanged() { requestPaint(); }
        }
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

    Canvas {
        visible: root.name === "calc"
        anchors.fill: parent
        onPaint: {
            var context = getContext("2d");
            context.reset();
            context.strokeStyle = String(root.color);
            context.fillStyle = String(root.color);
            context.lineWidth = Math.max(1.2, root.size * 0.08);
            context.strokeRect(root.size * 0.24, root.size * 0.1, root.size * 0.52, root.size * 0.8);
            context.fillRect(root.size * 0.33, root.size * 0.2, root.size * 0.34, root.size * 0.13);
            for (var row = 0; row < 3; row++) {
                for (var col = 0; col < 3; col++) {
                    var dot = Math.max(1.6, root.size * 0.07);
                    context.fillRect(root.size * (0.34 + col * 0.14) - dot / 2,
                                     root.size * (0.48 + row * 0.15) - dot / 2, dot, dot);
                }
            }
        }
        Connections {
            target: root
            function onColorChanged() { requestPaint(); }
            function onWidthChanged() { requestPaint(); }
            function onHeightChanged() { requestPaint(); }
        }
    }

    Canvas {
        visible: root.name === "sound" || root.name === "mute"
        anchors.fill: parent
        onPaint: {
            var context = getContext("2d");
            context.reset();
            context.fillStyle = String(root.color);
            context.strokeStyle = String(root.color);
            context.lineCap = "round";
            context.lineJoin = "round";
            context.beginPath();
            context.moveTo(root.size * 0.16, root.size * 0.38);
            context.lineTo(root.size * 0.34, root.size * 0.38);
            context.lineTo(root.size * 0.58, root.size * 0.2);
            context.lineTo(root.size * 0.58, root.size * 0.8);
            context.lineTo(root.size * 0.34, root.size * 0.62);
            context.lineTo(root.size * 0.16, root.size * 0.62);
            context.closePath();
            context.fill();
            context.lineWidth = Math.max(1.2, root.size * 0.09);
            if (root.name === "sound") {
                context.beginPath();
                context.arc(root.size * 0.6, root.size * 0.5, root.size * 0.17, -0.9, 0.9);
                context.stroke();
                context.beginPath();
                context.arc(root.size * 0.6, root.size * 0.5, root.size * 0.29, -0.9, 0.9);
                context.stroke();
            } else {
                context.beginPath();
                context.moveTo(root.size * 0.68, root.size * 0.36);
                context.lineTo(root.size * 0.88, root.size * 0.64);
                context.moveTo(root.size * 0.68, root.size * 0.64);
                context.lineTo(root.size * 0.88, root.size * 0.36);
                context.stroke();
            }
        }
        Connections {
            target: root
            function onColorChanged() { requestPaint(); }
            function onWidthChanged() { requestPaint(); }
            function onHeightChanged() { requestPaint(); }
        }
    }
}
