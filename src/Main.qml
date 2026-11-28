import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 400
    height: 568
    minimumWidth: 300
    minimumHeight: 430
    visible: false
    title: qsTr("Calculator")

    readonly property bool darkMode: backend.darkMode
    readonly property color pageColor: backend.themeBackground
    readonly property color inkColor: backend.themeForeground
    readonly property color accentColor: backend.themeAccent
    // Sizes are expressed at a 400 × 568 design size; scientific mode grows
    // the window downwards instead of widening the keypad, so the interface
    // keeps the same proportions on a narrow Hyprland window.
    readonly property int designWidth: 400
    readonly property int designHeight: backend.scientific ? 760 : 568
    readonly property real uiScale: Math.min(width / designWidth, height / designHeight)

    function mixColors(base, tint, amount) {
        return Qt.rgba(
            base.r + (tint.r - base.r) * amount,
            base.g + (tint.g - base.g) * amount,
            base.b + (tint.b - base.b) * amount, 1);
    }
    readonly property color mutedColor: mixColors(pageColor, inkColor, 0.5)

    function scaledSize(pixels) {
        return Math.max(1, Math.round(pixels * uiScale));
    }

    function toggleScientific() {
        var scale = uiScale;
        backend.scientific = !backend.scientific;
        height = Math.max(minimumHeight, Math.round(designHeight * scale));
    }

    function openModes() {
        modesMenu.popup(modesButton.x - win.scaledSize(150), modesButton.y + modesButton.height);
    }

    function openCurrency(target) {
        currencyPopup.target = target;
        searchField.text = "";
        currencyPopup.open();
        searchField.forceActiveFocus();
    }

    // The swap keeps the number on screen and carries the converted amount
    // into the primary slot: 1965.47 MXN / 100 USD -> 100 MXN / 5.09 USD.
    function swapCurrencies() {
        var converted = currency.convert(backend.value, currency.primaryCode, currency.secondaryCode);
        currency.swap();
        backend.setValue(converted);
    }

    Material.theme: darkMode ? Material.Dark : Material.Light
    Material.accent: backend.themeAccent
    color: pageColor

    Shortcut {
        sequences: ["Ctrl+C", "Meta+C"]
        context: Qt.ApplicationShortcut
        onActivated: backend.copyResult()
    }

    Shortcut {
        sequences: ["Ctrl+V", "Meta+V"]
        context: Qt.ApplicationShortcut
        onActivated: backend.pasteNumber()
    }

    Shortcut {
        sequence: "Ctrl+Q"
        context: Qt.ApplicationShortcut
        onActivated: win.close()
    }

    Menu {
        id: modesMenu
        parent: face
        width: win.scaledSize(200)
        onClosed: face.forceActiveFocus()
        MenuItem {
            text: qsTr("Basic")
            checkable: true
            checked: !backend.scientific
            onTriggered: { if (backend.scientific) win.toggleScientific(); modesMenu.close(); }
        }
        MenuItem {
            text: qsTr("Scientific")
            checkable: true
            checked: backend.scientific
            onTriggered: { if (!backend.scientific) win.toggleScientific(); modesMenu.close(); }
        }
        MenuSeparator {}
        MenuItem {
            text: qsTr("Convert")
            checkable: true
            checked: backend.convert
            onTriggered: { backend.convert = checked; modesMenu.close(); }
        }
    }

    Item {
        id: face
        anchors.fill: parent
        anchors.margins: win.scaledSize(20)
        focus: true

        readonly property var numpadKeys: ({
            [Qt.Key_Insert]: "0", [Qt.Key_End]: "1", [Qt.Key_Down]: "2",
            [Qt.Key_PageDown]: "3", [Qt.Key_Left]: "4", [Qt.Key_Clear]: "5",
            [Qt.Key_Right]: "6", [Qt.Key_Home]: "7", [Qt.Key_Up]: "8",
            [Qt.Key_PageUp]: "9", [Qt.Key_Delete]: "."
        })

        Keys.onPressed: function(event) {
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                return;

            if ((event.modifiers & Qt.KeypadModifier) && event.key in numpadKeys) {
                backend.pressKey(numpadKeys[event.key]);
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.text === "=") {
                backend.pressKey("=");
            } else if (event.key === Qt.Key_Up) {
                backend.pressKey("recall");
            } else if (event.key === Qt.Key_Backspace) {
                backend.pressKey("backspace");
            } else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Delete) {
                if (historyPopup.opened) historyPopup.close();
                else if (currencyPopup.opened) currencyPopup.close();
                else backend.pressKey("clear");
            } else if (event.text === "," || event.text === ".") {
                backend.pressKey(".");
            } else if (event.text === "s" || event.text === "S") {
                backend.pressKey("sign");
            } else if (event.text === "c" || event.text === "C") {
                backend.pressKey("clear");
            } else if (event.text === "x" || event.text === "X") {
                backend.pressKey("*");
            } else if (/^[0-9+-*/%^()]$/.test(event.text)) {
                backend.pressKey(event.text);
            } else {
                return;
            }
            event.accepted = true;
        }

        Item {
            id: displayArea
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: divider.top
            anchors.leftMargin: win.scaledSize(8)
            anchors.rightMargin: win.scaledSize(8)
            anchors.bottomMargin: win.scaledSize(24)

            Item {
                id: headerRow
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: win.scaledSize(40)

                Rectangle {
                    id: historyButton
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.scaledSize(40)
                    height: win.scaledSize(40)
                    radius: width / 2
                    color: win.mixColors(win.pageColor, win.inkColor,
                        historyArea.containsMouse || historyArea.pressed ? 0.16 : 0.08)

                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("History")
                    Accessible.onPressAction: historyPopup.open()

                    Item {
                        anchors.centerIn: parent
                        width: win.scaledSize(20)
                        height: width
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: Math.max(1, parent.width * 0.07)
                            border.color: win.inkColor
                        }
                        Rectangle {
                            x: parent.width / 2 - Math.max(1, parent.width * 0.035)
                            y: parent.height * 0.22
                            width: Math.max(2, parent.width * 0.07)
                            height: parent.height * 0.3
                            color: win.inkColor
                        }
                        Rectangle {
                            x: parent.width / 2
                            y: parent.height / 2 - Math.max(1, parent.width * 0.035)
                            width: parent.width * 0.24
                            height: Math.max(2, parent.width * 0.07)
                            color: win.inkColor
                        }
                    }
                    MouseArea {
                        id: historyArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: historyPopup.open()
                    }
                }

                Rectangle {
                    id: modesButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.scaledSize(40)
                    height: win.scaledSize(40)
                    radius: width / 2
                    color: win.mixColors(win.pageColor, win.inkColor,
                        modesArea.containsMouse || modesArea.pressed ? 0.16 : 0.08)

                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Modes")
                    Accessible.onPressAction: win.openModes()

                    Grid {
                        anchors.centerIn: parent
                        rows: 3
                        columns: 3
                        spacing: win.scaledSize(3)
                        Repeater {
                            model: 9
                            Rectangle {
                                width: win.scaledSize(4)
                                height: win.scaledSize(4)
                                color: win.inkColor
                            }
                        }
                    }
                    MouseArea {
                        id: modesArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: win.openModes()
                    }
                }
            }

            Text {
                id: expressionText
                anchors.top: headerRow.bottom
                anchors.topMargin: win.scaledSize(6)
                anchors.left: parent.left
                anchors.right: parent.right
                text: backend.expression
                color: win.mutedColor
                elide: Text.ElideLeft
                font.family: "iA Writer Mono S"
                font.pixelSize: win.scaledSize(21)
            }

            Item {
                id: amountArea
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: win.scaledSize(backend.convert ? 108 : 80)

                Text {
                    id: swapButton
                    visible: backend.convert
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u2191\u2193"
                    color: win.accentColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: win.scaledSize(28)

                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Swap currencies")
                    MouseArea {
                        anchors.fill: parent
                        onClicked: win.swapCurrencies()
                    }
                }

                Item {
                    id: numbers
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: swapButton.visible ? swapButton.right : parent.left
                    anchors.leftMargin: swapButton.visible ? win.scaledSize(10) : 0
                    anchors.right: parent.right

                    Text {
                        id: primaryText
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignTop
                        text: backend.convert ? backend.formatValue(backend.value) + " " + currency.primaryCode : backend.display
                        color: win.inkColor
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: win.scaledSize(22)
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(backend.convert ? 52 : 76)

                        MouseArea {
                            anchors.fill: parent
                            onClicked: { if (backend.convert) win.openCurrency(1); }
                        }
                    }

                    Text {
                        id: secondaryText
                        visible: backend.convert
                        anchors.top: primaryText.bottom
                        anchors.topMargin: win.scaledSize(4)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        horizontalAlignment: Text.AlignRight
                        text: backend.formatValue(currency.convert(backend.value, currency.primaryCode, currency.secondaryCode))
                              + " " + currency.secondaryCode
                        color: win.mutedColor
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: win.scaledSize(16)
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(34)

                        MouseArea {
                            anchors.fill: parent
                            onClicked: win.openCurrency(2)
                        }
                    }

                    Text {
                        visible: backend.convert
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        width: parent.width * 0.6
                        text: currency.updatedLabel
                        color: win.mutedColor
                        elide: Text.ElideLeft
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(11)
                    }
                }
            }
        }

        Rectangle {
            id: divider
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: backend.scientific ? scientificPad.top : keypad.top
            anchors.bottomMargin: win.scaledSize(backend.scientific ? 10 : 22)
            height: 1
            color: win.mixColors(win.pageColor, win.inkColor, 0.16)
        }

        GridLayout {
            id: scientificPad
            visible: backend.scientific
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: keypad.top
            anchors.bottomMargin: win.scaledSize(8)
            height: win.scaledSize(200)
            columns: 4
            rowSpacing: win.scaledSize(5)
            columnSpacing: win.scaledSize(7)

            Repeater {
                model: win.scientificKeys
                CalcButton {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    label: modelData.key === "angle" ? (backend.degrees ? "deg" : "rad") : modelData.label
                    keyValue: modelData.key
                    kind: "function"
                    accessibleName: modelData.name === undefined ? "" : modelData.name
                    pageColor: win.pageColor
                    inkColor: win.inkColor
                    accentColor: win.accentColor
                    onActivated: backend.pressKey(keyValue)
                }
            }
        }

        GridLayout {
            id: keypad
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.round(parent.height * (backend.scientific ? 0.46 : 0.68))
            columns: 4
            rowSpacing: win.scaledSize(12)
            columnSpacing: win.scaledSize(12)

            Repeater {
                model: win.basicKeys
                CalcButton {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    label: modelData.label
                    keyValue: modelData.key
                    kind: modelData.kind
                    accessibleName: modelData.name === undefined ? "" : modelData.name
                    iconName: modelData.icon === undefined ? "" : modelData.icon
                    pageColor: win.pageColor
                    inkColor: win.inkColor
                    accentColor: win.accentColor
                    onActivated: backend.pressKey(keyValue)
                }
            }
        }

        Popup {
            id: historyPopup
            parent: face
            x: 0
            y: win.scaledSize(44)
            width: win.scaledSize(300)
            height: win.scaledSize(260)
            padding: win.scaledSize(8)
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            onClosed: face.forceActiveFocus()

            Rectangle {
                anchors.fill: parent
                color: win.pageColor
                border.width: 1
                border.color: win.mixColors(win.pageColor, win.inkColor, 0.16)
                radius: win.scaledSize(10)
                z: -1
            }

            Column {
                anchors.fill: parent
                spacing: win.scaledSize(4)

                Item {
                    width: parent.width
                    height: win.scaledSize(26)
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("History")
                        color: win.inkColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(16)
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Clear")
                        color: win.accentColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(14)
                        MouseArea {
                            anchors.fill: parent
                            onClicked: backend.clearHistory()
                        }
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - win.scaledSize(30)
                    model: backend.history
                    clip: true
                    delegate: Item {
                        width: ListView.view.width
                        height: win.scaledSize(30)
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideLeft
                            text: modelData
                            color: win.inkColor
                            font.family: "iA Writer Mono S"
                            font.pixelSize: win.scaledSize(14)
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                backend.recallAt(index);
                                historyPopup.close();
                            }
                        }
                    }
                }
            }
        }

        Popup {
            id: currencyPopup
            parent: face
            property int target: 1
            x: Math.max(0, parent.width - win.scaledSize(170))
            y: win.scaledSize(180)
            width: win.scaledSize(170)
            height: win.scaledSize(260)
            padding: win.scaledSize(8)
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            onClosed: face.forceActiveFocus()

            Rectangle {
                anchors.fill: parent
                color: win.pageColor
                border.width: 1
                border.color: win.mixColors(win.pageColor, win.inkColor, 0.16)
                radius: win.scaledSize(10)
                z: -1
            }

            Column {
                anchors.fill: parent
                spacing: win.scaledSize(4)

                TextField {
                    id: searchField
                    width: parent.width
                    placeholderText: qsTr("Search")
                    font.pixelSize: win.scaledSize(14)
                    Material.theme: win.Material.theme
                    Material.accent: win.accentColor
                }

                ListView {
                    width: parent.width
                    height: parent.height - searchField.height - win.scaledSize(4)
                    model: currency.filterCodes(searchField.text)
                    clip: true
                    delegate: Item {
                        width: ListView.view.width
                        height: win.scaledSize(30)
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            color: win.inkColor
                            font.family: "iA Writer Mono S"
                            font.pixelSize: win.scaledSize(15)
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (currencyPopup.target === 1) currency.setPrimaryCode(modelData);
                                else currency.setSecondaryCode(modelData);
                                currencyPopup.close();
                            }
                        }
                    }
                }
            }
        }
    }

    readonly property var scientificKeys: [
        { label: "(", key: "(", name: qsTr("Open parenthesis") },
        { label: ")", key: ")", name: qsTr("Close parenthesis") },
        { label: "deg", key: "angle", name: qsTr("Degrees or radians") },
        { label: "1/x", key: "reciprocal", name: qsTr("Reciprocal") },
        { label: "sin", key: "sin" }, { label: "cos", key: "cos" },
        { label: "tan", key: "tan" }, { label: "x²", key: "square", name: qsTr("Square") },
        { label: "asin", key: "asin" }, { label: "acos", key: "acos" },
        { label: "atan", key: "atan" }, { label: "x³", key: "cube", name: qsTr("Cube") },
        { label: "ln", key: "ln" }, { label: "log", key: "log" },
        { label: "e^x", key: "exp", name: qsTr("Exponential") },
        { label: "√", key: "sqrt", name: qsTr("Square root") },
        { label: "π", key: "pi", name: "pi" }, { label: "e", key: "e", name: "e" },
        { label: "n!", key: "factorial", name: qsTr("Factorial") },
        { label: "x^y", key: "^", name: qsTr("Power") }
    ]

    readonly property var basicKeys: [
        { label: "AC", key: "clear", kind: "number" },
        { label: "±", key: "sign", kind: "number" },
        { label: "%", key: "%", kind: "number" },
        { label: "÷", key: "÷", kind: "operator" },
        { label: "7", key: "7", kind: "number" },
        { label: "8", key: "8", kind: "number" },
        { label: "9", key: "9", kind: "number" },
        { label: "×", key: "×", kind: "operator" },
        { label: "4", key: "4", kind: "number" },
        { label: "5", key: "5", kind: "number" },
        { label: "6", key: "6", kind: "number" },
        { label: "−", key: "-", kind: "operator" },
        { label: "1", key: "1", kind: "number" },
        { label: "2", key: "2", kind: "number" },
        { label: "3", key: "3", kind: "number" },
        { label: "+", key: "+", kind: "operator" },
        { label: "0", key: "0", kind: "number" },
        { label: ".", key: ".", kind: "number" },
        { label: "", key: "backspace", kind: "number", icon: "backspace" },
        { label: "=", key: "=", kind: "equals" }
    ]

    Component.onCompleted: {
        var size = backend.defaultWindowSize();
        width = size.width;
        height = Math.max(height, size.height);
        visible = true;
    }
}
