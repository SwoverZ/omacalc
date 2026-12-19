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

    onActiveChanged: {
        if (active && !historyOpen && !currencyPopup.opened && !modesPopup.opened)
            face.forceActiveFocus();
    }

    // Qt can clear focus while the window is being mapped; set it again once
    // the first frame has been shown so typing works immediately on launch.
    Timer {
        interval: 250
        running: true
        repeat: false
        onTriggered: face.forceActiveFocus()
    }

    readonly property bool darkMode: backend.darkMode
    // Omarchy theme colors, cross-faded over half a second when the theme
    // changes instead of snapping; everything derived from these follows.
    property color pageColor: backend.themeBackground
    property color inkColor: backend.themeForeground
    property color accentColor: backend.themeAccent

    Behavior on pageColor {
        ColorAnimation { duration: 500; easing.type: Easing.InOutCubic }
    }
    Behavior on inkColor {
        ColorAnimation { duration: 500; easing.type: Easing.InOutCubic }
    }
    Behavior on accentColor {
        ColorAnimation { duration: 500; easing.type: Easing.InOutCubic }
    }
    // Sizes are expressed at a 400 × 568 design size; scientific mode grows
    // the window downwards instead of widening the keypad, so the interface
    // keeps the same proportions on a narrow Hyprland window.
    readonly property int designWidth: 400
    readonly property int designHeight: backend.scientific ? 840 : 568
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

    function applyDefaultSize(startup) {
        var size = backend.defaultWindowSize();
        // A floating window can be limited by the monitor work area. Scale the
        // whole design down instead of clipping the keypad.
        var available = Screen.desktopAvailableHeight;
        if (available > 0 && size.height > available) {
            var factor = available / size.height;
            size.height = Math.round(size.height * factor);
            size.width = Math.round(size.width * factor);
        }
        // Under Hyprland the compositor owns the animated resize; elsewhere
        // the QML window size is authoritative and must be set directly.
        if (startup || !backend.isHyprland()) {
            width = size.width;
            height = Math.max(minimumHeight, size.height);
        }
        // Do not change the QML height at runtime: if the compositor ignores a
        // client resize that would desync the layout from the real window.
        Qt.callLater(function() { backend.resizeWindow(size.width, size.height); });
    }

    Connections {
        target: backend
        function onScientificChanged() { win.applyDefaultSize(false); }
    }

    function toggleScientific() {
        backend.scientific = !backend.scientific;
    }

    // History subview state. The slide offset animates together with the
    // views' fades so the transition reads as one motion.
    property bool historyOpen: false
    property bool confirmClear: false
    property real historySlideX: 48

    Behavior on historySlideX {
        NumberAnimation {
            duration: 240
            easing.type: Easing.InOutCubic
        }
    }

    // History clear animation: the list fades/slides out, then entries go.
    property bool clearingHistory: false
    property real historyClearX: 0

    Behavior on historyClearX {
        NumberAnimation {
            duration: 240
            easing.type: Easing.InOutCubic
        }
    }

    Timer {
        id: clearAnimTimer
        interval: 300
        onTriggered: {
            backend.clearHistory();
            win.clearingHistory = false;
            win.historyClearX = 0;
        }
    }

    // Single driver for every convert-mode transition (amounts, codes and
    // the swap arrows fade and move together, with no positional jumps).
    property real convertAmount: backend.convert ? 1 : 0

    Behavior on convertAmount {
        NumberAnimation {
            duration: 240
            easing.type: Easing.InOutCubic
        }
    }

    // Brief dip when the conversion pair changes (picker selection or swap).
    SequentialAnimation {
        id: unitSwitchFade
        running: false
        ParallelAnimation {
            NumberAnimation { target: primaryCodeText; property: "opacity"; to: 0.25; duration: 90 }
            NumberAnimation { target: secondaryCodeText; property: "opacity"; to: 0.25; duration: 90 }
            NumberAnimation { target: secondaryAmount; property: "opacity"; to: 0.25; duration: 90 }
        }
        ParallelAnimation {
            NumberAnimation { target: primaryCodeText; property: "opacity"; to: 1; duration: 160 }
            NumberAnimation { target: secondaryCodeText; property: "opacity"; to: 1; duration: 160 }
            NumberAnimation { target: secondaryAmount; property: "opacity"; to: 1; duration: 160 }
        }
    }

    function pulseUnits() {
        unitSwitchFade.restart();
    }

    Timer {
        id: clearConfirmTimer
        interval: 3000
        onTriggered: win.confirmClear = false
    }

    function openHistory() {
        confirmClear = false;
        historyOpen = true;
        historySlideX = 0;
    }

    function closeHistory() {
        historyOpen = false;
        confirmClear = false;
        clearConfirmTimer.stop();
        historySlideX = 48;
        face.forceActiveFocus();
    }

    function toggleHistory() {
        if (historyOpen) closeHistory();
        else openHistory();
    }

    // The top-right button opens Modes normally; inside the history subview
    // it is Clear, armed by a first click (red check) and fired by a second.
    function rightButtonAction() {
        if (!historyOpen) {
            win.openModes();
            return;
        }
        if (!confirmClear) {
            confirmClear = true;
            clearConfirmTimer.restart();
        } else {
            clearingHistory = true;
            historyClearX = -win.scaledSize(14);
            clearAnimTimer.restart();
            confirmClear = false;
            clearConfirmTimer.stop();
        }
    }

    function openModes() {
        if (modesPopup.opened) {
            modesPopup.close();
            return;
        }
        var pos = modesButton.mapToItem(face, 0, modesButton.height);
        modesPopup.x = Math.min(Math.max(0, pos.x + modesButton.width - modesPopup.width),
                                face.width - modesPopup.width);
        modesPopup.y = pos.y + win.scaledSize(6);
        modesPopup.open();
    }

    function categoryTitle(category) {
        switch (category) {
        case "angle": return qsTr("Angle");
        case "area": return qsTr("Area");
        case "data": return qsTr("Data");
        case "energy": return qsTr("Energy");
        case "force": return qsTr("Force");
        case "volume": return qsTr("Volume");
        case "length": return qsTr("Length");
        case "power": return qsTr("Power");
        case "pressure": return qsTr("Pressure");
        case "speed": return qsTr("Speed");
        case "temperature": return qsTr("Temperature");
        case "time": return qsTr("Time");
        case "weight": return qsTr("Weight");
        default: return category;
        }
    }

    // Flat picker model: a header row per non-empty section, then its items.
    // Currencies first, then every unit category in Units::categoryIds order.
    function pickerModel() {
        var items = [];
        var query = searchField.text;
        var codes = currency.filterCodes(query);
        if (codes.length > 0) {
            items.push({ type: "header", title: qsTr("Currency") });
            for (var i = 0; i < codes.length; i++)
                items.push({ type: "currency", code: codes[i] });
        }
        var categories = units.categoryIds();
        for (var c = 0; c < categories.length; c++) {
            var found = units.filterUnits(categories[c], query);
            if (found.length === 0)
                continue;
            items.push({ type: "header", title: categoryTitle(categories[c]) });
            for (var u = 0; u < found.length; u++)
                items.push({ type: "unit", category: categories[c], unit: found[u] });
        }
        return items;
    }

    function findPickerIndex() {
        var items = pickerModel();
        var asCurrency = units.mode === "currency";
        var wantedCode = currencyPopup.target === 1 ? currency.primaryCode : currency.secondaryCode;
        var wantedUnit = currencyPopup.target === 1 ? units.primaryUnit : units.secondaryUnit;
        for (var i = 0; i < items.length; i++) {
            var item = items[i];
            if (asCurrency && item.type === "currency" && item.code === wantedCode)
                return i;
            if (!asCurrency && item.type === "unit" && item.unit === wantedUnit)
                return i;
        }
        return -1;
    }

    function openCurrency(target) {
        if (currencyPopup.opened && currencyPopup.target === target) {
            currencyPopup.close();
            return;
        }
        var anchor = target === 1 ? primaryCodeArea : secondaryCodeArea;
        var pos = anchor.mapToItem(face, 0, anchor.height);
        currencyPopup.target = target;
        // The code area includes a little padding on the right; align the
        // popup with the visible code and chevron instead of that padding.
        var anchorRight = pos.x + anchor.width - win.scaledSize(10);
        currencyPopup.x = Math.min(Math.max(0, anchorRight - currencyPopup.width),
                                   face.width - currencyPopup.width);
        currencyPopup.y = pos.y + win.scaledSize(6);
        searchField.text = "";
        currencyPopup.open();
        searchField.forceActiveFocus();
        Qt.callLater(function() {
            var index = win.findPickerIndex();
            if (index >= 0) currencyList.positionViewAtIndex(index, ListView.Contain);
        });
    }

    // The swap keeps the number on screen and carries the converted amount
    // into the primary slot: 1965.47 MXN / 100 USD -> 100 MXN / 5.09 USD.
    function swapCurrencies() {
        if (units.mode === "currency") {
            var converted = currency.convert(backend.value, currency.primaryCode, currency.secondaryCode);
            currency.swap();
            backend.setValue(converted);
        } else {
            var convertedUnit = units.convert(backend.value, units.primaryUnit, units.secondaryUnit);
            units.swap();
            backend.setValue(convertedUnit);
        }
        pulseUnits();
        face.forceActiveFocus();
    }

    Material.theme: darkMode ? Material.Dark : Material.Light
    Material.accent: accentColor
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

    Popup {
        id: modesPopup
        parent: face
        width: win.scaledSize(210)
        height: win.scaledSize(162)
        padding: win.scaledSize(6)
        closePolicy: Popup.CloseOnEscape
        onClosed: face.forceActiveFocus()

        background: Rectangle {
            radius: win.scaledSize(12)
            color: win.pageColor
            border.width: 1
            border.color: win.mixColors(win.pageColor, win.inkColor, 0.16)
        }

        Column {
            anchors.fill: parent
            spacing: 2

            Item {
                width: parent.width
                height: win.scaledSize(34)
                Rectangle {
                    anchors.fill: parent
                    radius: win.scaledSize(8)
                    color: basicArea.containsMouse ? win.mixColors(win.pageColor, win.inkColor, 0.08) : "transparent"
                }
                UiIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "calc"
                    size: win.scaledSize(15)
                    color: win.inkColor
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(30)
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Basic")
                    color: win.inkColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: win.scaledSize(15)
                }
                UiIcon {
                    visible: !backend.scientific
                    anchors.right: parent.right
                    anchors.rightMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "check"
                    size: win.scaledSize(15)
                    color: win.accentColor
                }
                MouseArea {
                    id: basicArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (backend.scientific) win.toggleScientific();
                        modesPopup.close();
                    }
                }
            }

            Item {
                width: parent.width
                height: win.scaledSize(34)
                Rectangle {
                    anchors.fill: parent
                    radius: win.scaledSize(8)
                    color: scientificArea.containsMouse ? win.mixColors(win.pageColor, win.inkColor, 0.08) : "transparent"
                }
                UiIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "fx"
                    size: win.scaledSize(15)
                    color: win.inkColor
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(30)
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Scientific")
                    color: win.inkColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: win.scaledSize(15)
                }
                UiIcon {
                    visible: backend.scientific
                    anchors.right: parent.right
                    anchors.rightMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "check"
                    size: win.scaledSize(15)
                    color: win.accentColor
                }
                MouseArea {
                    id: scientificArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (!backend.scientific) win.toggleScientific();
                        modesPopup.close();
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: win.mixColors(win.pageColor, win.inkColor, 0.14)
            }

            Item {
                width: parent.width
                height: win.scaledSize(34)
                Rectangle {
                    anchors.fill: parent
                    radius: win.scaledSize(8)
                    color: convertArea.containsMouse ? win.mixColors(win.pageColor, win.inkColor, 0.08) : "transparent"
                }
                UiIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "convert"
                    size: win.scaledSize(15)
                    color: win.inkColor
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(30)
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Convert")
                    color: win.inkColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: win.scaledSize(15)
                }
                UiIcon {
                    visible: backend.convert
                    anchors.right: parent.right
                    anchors.rightMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: "check"
                    size: win.scaledSize(15)
                    color: win.accentColor
                }
                MouseArea {
                    id: convertArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        backend.convert = !backend.convert;
                        modesPopup.close();
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: win.mixColors(win.pageColor, win.inkColor, 0.14)
            }

            Item {
                width: parent.width
                height: win.scaledSize(34)
                Rectangle {
                    anchors.fill: parent
                    radius: win.scaledSize(8)
                    color: soundArea.containsMouse ? win.mixColors(win.pageColor, win.inkColor, 0.08) : "transparent"
                }
                UiIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(6)
                    anchors.verticalCenter: parent.verticalCenter
                    name: backend.soundMuted ? "mute" : "sound"
                    size: win.scaledSize(16)
                    color: win.inkColor
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: win.scaledSize(30)
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr(backend.soundMuted ? "Activate sound" : "Mute")
                    color: win.inkColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: win.scaledSize(15)
                }
                MouseArea {
                    id: soundArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        backend.soundMuted = !backend.soundMuted;
                        if (!backend.soundMuted) backend.playTap();
                        modesPopup.close();
                    }
                }
            }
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

            if (win.historyOpen) {
                if (event.key === Qt.Key_Escape) {
                    win.closeHistory();
                } else if (event.key === Qt.Key_Up) {
                    historyList.currentIndex = Math.max(0, historyList.currentIndex - 1);
                } else if (event.key === Qt.Key_Down) {
                    historyList.currentIndex = Math.min(historyList.count - 1, historyList.currentIndex + 1);
                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                           && historyList.count > 0 && historyList.currentIndex >= 0) {
                    backend.recallAt(historyList.currentIndex);
                    win.closeHistory();
                } else {
                    return;
                }
                event.accepted = true;
                return;
            }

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
                if (currencyPopup.opened) currencyPopup.close();
                else backend.pressKey("clear");
            } else if (event.text === "," || event.text === ".") {
                backend.pressKey(".");
            } else if (event.text === "s" || event.text === "S") {
                backend.pressKey("sign");
            } else if (event.text === "c" || event.text === "C") {
                backend.pressKey("clear");
            } else if (event.text === "x" || event.text === "X") {
                backend.pressKey("*");
            } else if (event.text.length === 1 && "0123456789+-*/%^()".indexOf(event.text) >= 0) {
                backend.pressKey(event.text);
            } else {
                return;
            }
            backend.playTap();
            event.accepted = true;
        }

        Item {
            id: headerRow
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: win.scaledSize(8)
            anchors.rightMargin: win.scaledSize(8)
            height: win.scaledSize(40)

            Item {
                id: historyButton
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: win.scaledSize(40)
                height: win.scaledSize(40)

                Accessible.role: Accessible.Button
                Accessible.name: win.historyOpen ? qsTr("Back") : qsTr("History")
                Accessible.onPressAction: win.toggleHistory()

                UiIcon {
                    anchors.centerIn: parent
                    name: win.historyOpen ? "back" : "clock"
                    size: win.scaledSize(20)
                    color: win.inkColor
                    opacity: historyArea.containsMouse || historyArea.pressed ? 1.0 : 0.75
                }
                MouseArea {
                    id: historyArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: win.toggleHistory()
                }
            }

            Item {
                id: modesButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: win.scaledSize(40)
                height: win.scaledSize(40)

                Accessible.role: Accessible.Button
                Accessible.name: win.historyOpen ? qsTr("Clear") : qsTr("Modes")
                Accessible.onPressAction: win.rightButtonAction()

                UiIcon {
                    anchors.centerIn: parent
                    name: win.historyOpen ? (win.confirmClear ? "check" : "trash") : "calc"
                    size: win.scaledSize(20)
                    color: win.historyOpen && (win.confirmClear || modesArea.containsMouse || modesArea.pressed)
                           ? "#e5484d" : win.inkColor
                    opacity: modesArea.containsMouse || modesArea.pressed ? 1.0 : 0.75
                }
                MouseArea {
                    id: modesArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: win.rightButtonAction()
                }
            }
        }


        Item {
            id: mainView
            anchors.top: headerRow.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            opacity: win.historyOpen ? 0 : 1
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.InOutCubic
                }
            }

        Item {
            id: displayArea
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: win.scaledSize(8)
            anchors.rightMargin: win.scaledSize(8)
            // Fixed height in both convert states: the keypad below keeps
            // its size when Convert toggles. Clip so fading amounts never
            // paint over the divider or the keypad during the transition.
            height: win.scaledSize(196)
            clip: true

            Text {
                id: expressionText
                anchors.top: parent.top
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
                anchors.bottomMargin: win.scaledSize(16)
                anchors.left: parent.left
                anchors.right: parent.right
                height: win.scaledSize(100)

                Text {
                    id: swapButton
                    opacity: win.convertAmount
                    visible: opacity > 0.01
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
                    anchors.left: parent.left
                    anchors.leftMargin: (swapButton.width + win.scaledSize(10)) * win.convertAmount
                    anchors.right: parent.right

                    Text {
                        id: primaryAmount
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.rightMargin: (primaryCodeArea.width + win.scaledSize(8)) * win.convertAmount
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignTop
                        // Always show the display string so a just-typed decimal
                        // point (and trailing zeros) stay visible in convert mode.
                        text: backend.display
                        color: win.inkColor
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: win.scaledSize(22)
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(Math.round(76 - 24 * win.convertAmount))
                    }

                    Item {
                        id: primaryCodeArea
                        opacity: win.convertAmount
                        visible: opacity > 0.01
                        anchors.right: parent.right
                        anchors.bottom: primaryAmount.bottom
                        anchors.bottomMargin: win.scaledSize(8)
                        height: win.scaledSize(26)
                        width: primaryCodeText.implicitWidth + win.scaledSize(20)

                        Text {
                            id: primaryCodeText
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: units.mode === "currency" ? currency.primaryCode : units.unitSymbol(units.primaryUnit)
                            color: win.inkColor
                            font.family: "iA Writer Mono S"
                            font.pixelSize: win.scaledSize(21)
                        }
                        Text {
                            anchors.left: primaryCodeText.right
                            anchors.leftMargin: win.scaledSize(3)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u25be"
                            color: win.mutedColor
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: win.scaledSize(13)
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: win.openCurrency(1)
                        }
                    }

                    Text {
                        id: secondaryAmount
                        opacity: win.convertAmount
                        visible: opacity > 0.01
                        anchors.left: parent.left
                        anchors.right: secondaryCodeArea.left
                        anchors.rightMargin: win.scaledSize(8)
                        anchors.top: primaryAmount.bottom
                        anchors.topMargin: win.scaledSize(6)
                        horizontalAlignment: Text.AlignRight
                        text: units.mode === "currency"
                              ? backend.formatConverted(currency.convert(backend.value, currency.primaryCode, currency.secondaryCode))
                              : backend.formatValue(units.convert(backend.value, units.primaryUnit, units.secondaryUnit))
                        color: win.mutedColor
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: win.scaledSize(16)
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(34)
                    }

                    Item {
                        id: secondaryCodeArea
                        opacity: win.convertAmount
                        visible: opacity > 0.01
                        anchors.right: parent.right
                        anchors.bottom: secondaryAmount.bottom
                        anchors.bottomMargin: win.scaledSize(4)
                        height: win.scaledSize(22)
                        width: secondaryCodeText.implicitWidth + win.scaledSize(18)

                        Text {
                            id: secondaryCodeText
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: units.mode === "currency" ? currency.secondaryCode : units.unitSymbol(units.secondaryUnit)
                            color: win.mutedColor
                            font.family: "iA Writer Mono S"
                            font.pixelSize: win.scaledSize(17)
                        }
                        Text {
                            anchors.left: secondaryCodeText.right
                            anchors.leftMargin: win.scaledSize(3)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u25be"
                            color: win.mutedColor
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: win.scaledSize(11)
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: win.openCurrency(2)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: divider
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: displayArea.bottom
            anchors.topMargin: win.scaledSize(16)
            height: 1
            color: win.mixColors(win.pageColor, win.inkColor, 0.16)
        }

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: divider.bottom
            anchors.topMargin: win.scaledSize(10)
            anchors.bottom: parent.bottom
            spacing: win.scaledSize(8) * scientificPad.opacity

            GridLayout {
                id: scientificPad
                opacity: 0
                Component.onCompleted: opacity = backend.scientific ? 1 : 0
                visible: opacity > 0.01
                clip: true
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: win.scaledSize(240) * opacity

                Connections {
                    target: backend
                    function onScientificChanged() {
                        padAnimation.to = backend.scientific ? 1 : 0;
                        padAnimation.start();
                    }
                }
                PropertyAnimation {
                    id: padAnimation
                    target: scientificPad
                    property: "opacity"
                    duration: 240
                    easing.type: Easing.InOutCubic
                }
                columns: 4
                rowSpacing: win.scaledSize(8)
                columnSpacing: win.scaledSize(10)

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
                        onActivated: { backend.playTap(); backend.pressKey(keyValue); }
                    }
                }
            }

            GridLayout {
                id: keypad
                Layout.fillWidth: true
                Layout.fillHeight: true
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
                        onActivated: { backend.playTap(); backend.pressKey(keyValue); }
                    }
                }
            }
        }

        }

        Item {
            id: historyView
            anchors.top: headerRow.bottom
            anchors.bottom: parent.bottom
            x: win.scaledSize(8) + win.historySlideX
            width: parent.width - win.scaledSize(16)
            clip: true
            opacity: win.historyOpen ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.InOutCubic
                }
            }

            Text {
                visible: backend.history.length === 0
                opacity: backend.history.length === 0 ? 1 : 0
                anchors.centerIn: parent
                text: qsTr("No history")

                Behavior on opacity {
                    NumberAnimation { duration: 200 }
                }
                color: win.mutedColor
                font.family: "iA Writer Mono S"
                font.pixelSize: win.scaledSize(16)
            }

            ListView {
                id: historyList
                anchors.fill: parent
                opacity: win.clearingHistory ? 0 : 1
                transform: Translate { x: win.historyClearX }
                Behavior on opacity {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.InOutCubic
                    }
                }
                model: backend.history
                clip: true
                spacing: win.scaledSize(6)
                delegate: Item {
                    width: ListView.view.width
                    height: win.scaledSize(72)
                    readonly property string exprLine: {
                        var split = modelData.lastIndexOf(" = ");
                        return split >= 0 ? modelData.substring(0, split) : modelData;
                    }
                    readonly property string resultLine: {
                        var split = modelData.lastIndexOf(" = ");
                        return split >= 0 ? modelData.substring(split + 3) : "";
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: win.scaledSize(1)
                        radius: win.scaledSize(10)
                        color: rowHover.containsMouse || rowHover.pressed
                            ? win.mixColors(win.pageColor, win.inkColor, 0.07) : "transparent"
                        border.width: 1
                        border.color: rowHover.containsMouse || rowHover.pressed
                            ? win.mixColors(win.pageColor, win.inkColor, 0.28)
                            : win.mixColors(win.pageColor, win.inkColor, 0.10)
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: win.scaledSize(12)
                        anchors.right: parent.right
                        anchors.rightMargin: win.scaledSize(12)
                        anchors.top: parent.top
                        anchors.topMargin: win.scaledSize(12)
                        text: parent.exprLine
                        color: win.mutedColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(15)
                        elide: Text.ElideLeft
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: win.scaledSize(12)
                        anchors.right: parent.right
                        anchors.rightMargin: win.scaledSize(12)
                        anchors.top: parent.top
                        anchors.topMargin: win.scaledSize(34)
                        text: "= " + parent.resultLine
                        color: rowHover.containsMouse || rowHover.pressed ? win.accentColor : win.inkColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(27)
                        elide: Text.ElideLeft

                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }
                    }
                    MouseArea {
                        id: rowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            backend.recallAt(index);
                            win.closeHistory();
                        }
                    }
                }
            }
        }


        // Outside-click dismissal for the popups above: while one is open
        // these cover the face (below the popup itself), so any press on the
        // button that opened it - or anywhere else - only closes it.
        MouseArea {
            anchors.fill: parent
            enabled: modesPopup.opened
            onClicked: modesPopup.close()
        }
        MouseArea {
            anchors.fill: parent
            enabled: currencyPopup.opened
            onClicked: currencyPopup.close()
        }

        Popup {
            id: currencyPopup
            parent: face
            property int target: 1
            readonly property string selectedCode: target === 1 ? currency.primaryCode : currency.secondaryCode
            readonly property string selectedUnit: target === 1 ? units.primaryUnit : units.secondaryUnit
            x: Math.max(0, parent.width - win.scaledSize(300))
            y: win.scaledSize(180)
            width: win.scaledSize(300)
            height: win.scaledSize(300)
            padding: win.scaledSize(8)
            closePolicy: Popup.CloseOnEscape
            onClosed: face.forceActiveFocus()

            background: Rectangle {
                color: win.pageColor
                border.width: 1
                border.color: win.mixColors(win.pageColor, win.inkColor, 0.16)
                radius: win.scaledSize(12)
            }

            Column {
                anchors.fill: parent
                spacing: win.scaledSize(6)

                Item {
                    id: searchBox
                    width: parent.width
                    height: win.scaledSize(36)

                    TextField {
                        id: searchField
                        anchors.fill: parent
                        leftPadding: win.scaledSize(30)
                        rightPadding: win.scaledSize(10)
                        topPadding: 0
                        bottomPadding: 0
                        verticalAlignment: TextInput.AlignVCenter
                        color: win.inkColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(14)
                        Material.theme: win.Material.theme
                        Material.accent: win.accentColor

                        background: Rectangle {
                            radius: win.scaledSize(8)
                            color: win.mixColors(win.pageColor, win.inkColor, 0.06)
                            border.width: 1
                            border.color: searchField.activeFocus
                                ? win.accentColor
                                : win.mixColors(win.pageColor, win.inkColor, 0.12)
                        }
                    }
                    UiIcon {
                        anchors.left: parent.left
                        anchors.leftMargin: win.scaledSize(10)
                        anchors.verticalCenter: parent.verticalCenter
                        name: "search"
                        size: win.scaledSize(14)
                        color: searchField.activeFocus ? win.accentColor : win.mutedColor
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: win.scaledSize(30)
                        anchors.right: parent.right
                        anchors.rightMargin: win.scaledSize(10)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchField.text.length === 0 && !searchField.activeFocus
                        text: qsTr("Search")
                        color: win.mutedColor
                        font.family: "iA Writer Mono S"
                        font.pixelSize: win.scaledSize(14)
                    }
                }

                ListView {
                    id: currencyList
                    width: parent.width
                    height: parent.height - searchBox.height - win.scaledSize(6)
                    model: {
                        currency.localeName;  // re-filter when the language changes
                        return win.pickerModel();
                    }
                    clip: true
                    delegate: Item {
                        width: ListView.view.width
                        readonly property bool isHeader: modelData.type === "header"
                        readonly property bool isCurrency: modelData.type === "currency"
                        height: win.scaledSize(isHeader ? 32 : 34)

                        Rectangle {
                            visible: !parent.isHeader
                            anchors.fill: parent
                            anchors.margins: win.scaledSize(1)
                            radius: win.scaledSize(8)
                            color: rowArea.containsMouse
                                ? win.mixColors(win.pageColor, win.inkColor, 0.08)
                                : "transparent"
                        }

                        // Section header: accented title over a rule, so each
                        // block reads as a unit list with a clear start/end.
                        Text {
                            visible: parent.isHeader
                            anchors.left: parent.left
                            anchors.leftMargin: win.scaledSize(8)
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.title
                            color: win.accentColor
                            font.family: "iA Writer Mono S"
                            font.bold: true
                            font.pixelSize: win.scaledSize(14)
                        }
                        Rectangle {
                            visible: parent.isHeader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: win.scaledSize(8)
                            anchors.rightMargin: win.scaledSize(8)
                            anchors.bottom: parent.bottom
                            height: 1
                            color: win.mixColors(win.pageColor, win.inkColor, 0.14)
                        }

                        Item {
                            visible: parent.isCurrency
                            anchors.fill: parent

                            Text {
                                id: symbolText
                                anchors.left: parent.left
                                anchors.leftMargin: win.scaledSize(8)
                                anchors.verticalCenter: parent.verticalCenter
                                width: win.scaledSize(34)
                                horizontalAlignment: Text.AlignHCenter
                                text: currency.symbol(modelData.code)
                                color: win.mutedColor
                                font.family: "iA Writer Mono S"
                                font.pixelSize: win.scaledSize(14)
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: win.scaledSize(9)
                            }
                            Text {
                                id: codeText
                                anchors.left: symbolText.right
                                anchors.leftMargin: win.scaledSize(2)
                                anchors.verticalCenter: parent.verticalCenter
                                width: win.scaledSize(36)
                                text: modelData.code
                                color: win.inkColor
                                font.family: "iA Writer Mono S"
                                font.pixelSize: win.scaledSize(15)
                            }
                            Text {
                                anchors.left: codeText.right
                                anchors.leftMargin: win.scaledSize(8)
                                anchors.right: checkIcon.visible ? checkIcon.left : parent.right
                                anchors.rightMargin: win.scaledSize(8)
                                anchors.verticalCenter: parent.verticalCenter
                                visible: text.length > 0
                                text: currency.name(modelData.code)
                                color: win.mutedColor
                                font.family: "iA Writer Mono S"
                                font.pixelSize: win.scaledSize(13)
                                elide: Text.ElideRight
                            }
                        }

                        Item {
                            visible: !parent.isHeader && !parent.isCurrency
                            anchors.fill: parent

                            Text {
                                id: unitSymbolText
                                anchors.left: parent.left
                                anchors.leftMargin: win.scaledSize(8)
                                anchors.verticalCenter: parent.verticalCenter
                                width: win.scaledSize(46)
                                horizontalAlignment: Text.AlignHCenter
                                text: units.unitSymbol(modelData.unit)
                                color: win.mutedColor
                                font.family: "iA Writer Mono S"
                                font.pixelSize: win.scaledSize(13)
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: win.scaledSize(9)
                            }
                            Text {
                                anchors.left: unitSymbolText.right
                                anchors.leftMargin: win.scaledSize(6)
                                anchors.right: checkIcon.visible ? checkIcon.left : parent.right
                                anchors.rightMargin: win.scaledSize(8)
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr(units.unitName(modelData.unit))
                                color: win.inkColor
                                font.family: "iA Writer Mono S"
                                font.pixelSize: win.scaledSize(14)
                                elide: Text.ElideRight
                            }
                        }

                        UiIcon {
                            id: checkIcon
                            visible: (parent.isCurrency && units.mode === "currency"
                                      && modelData.code === currencyPopup.selectedCode)
                                     || (!parent.isHeader && !parent.isCurrency && units.mode !== "currency"
                                         && modelData.unit === currencyPopup.selectedUnit)
                            anchors.right: parent.right
                            anchors.rightMargin: win.scaledSize(8)
                            anchors.verticalCenter: parent.verticalCenter
                            name: "check"
                            size: win.scaledSize(14)
                            color: win.accentColor
                        }
                        MouseArea {
                            id: rowArea
                            visible: !parent.isHeader
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (modelData.type === "currency") {
                                    if (currencyPopup.target === 1) currency.setPrimaryCode(modelData.code);
                                    else currency.setSecondaryCode(modelData.code);
                                    units.setMode("currency");
                                } else if (modelData.type === "unit") {
                                    if (currencyPopup.target === 1) units.selectPrimary(modelData.unit);
                                    else units.selectSecondary(modelData.unit);
                                }
                                pulseUnits();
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
        applyDefaultSize(true);
        visible = true;
        face.forceActiveFocus();
        // The window may only become active after this callback, so retry
        // once the event loop has settled.
        Qt.callLater(function() { face.forceActiveFocus(); });
    }
}
