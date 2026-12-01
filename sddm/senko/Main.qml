/*
    Senko SDDM theme — same look as the Senko lock screen
    (~/.local/share/plasma/shells/senko.lockscreen).
    SPDX-License-Identifier: GPL-2.0-or-later
    Icons in ./icons are line icons in the Lucide style (ISC).
    Fonts: Nunito, Righteous (SIL OFL).
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Qt5Compat.GraphicalEffects as GE

import org.kde.plasma.private.battery
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator

Item {
    id: root
    width: Screen.width
    height: Screen.height

    // ── palette ──
    readonly property color glass: Qt.rgba(0x1b / 255, 0x16 / 255, 0x21 / 255, 0.58)
    readonly property color glassStrong: Qt.rgba(0x1b / 255, 0x16 / 255, 0x21 / 255, 0.78)
    readonly property color well: Qt.rgba(0.05, 0.03, 0.07, 0.42)
    readonly property color stroke: Qt.rgba(1, 1, 1, 0.13)
    readonly property color lavender: "#e4c2fa"
    readonly property color pink: "#f6aed4"
    readonly property color peach: "#ffcfa8"
    readonly property color ink: "#2a1428"
    readonly property color textMain: "#f4ecfb"
    readonly property color textDim: "#c9b9d9"
    readonly property string fontFamily: nunito.status === FontLoader.Ready ? nunito.name : "Nunito"
    readonly property string nameFamily: righteous.status === FontLoader.Ready ? righteous.name : "Righteous"
    readonly property string jpFamily: "Noto Serif CJK JP"
    readonly property var ru: Qt.locale("ru_RU")

    FontLoader { id: nunito; source: "fonts/Nunito[wght].ttf" }
    FontLoader { id: righteous; source: "fonts/Righteous-Regular.ttf" }

    BatteryControlModel { id: battery }
    KeyboardIndicator.KeyState { id: capsLockState; key: Qt.Key_CapsLock }

    // ── users ──
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string userName: ""
    property string userRealName: ""
    property string userIcon: ""
    Repeater {
        id: userRepeater
        model: userModel
        delegate: Item {
            required property int index
            required property string name
            required property string realName
            required property string icon
            readonly property bool current: index === root.userIndex
            function push() { root.userName = name; root.userRealName = realName; root.userIcon = icon }
            onCurrentChanged: if (current) push()
            Component.onCompleted: if (current) push()
        }
    }
    function nextUser(step) {
        if (userRepeater.count < 2) return;
        userIndex = (userIndex + step + userRepeater.count) % userRepeater.count;
        message = "";
        passwordBox.text = "";
        passwordBox.forceActiveFocus();
    }

    // ── sessions ──
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property var sessionNames: []
    Repeater {
        id: sessionRepeater
        model: sessionModel
        delegate: Item {
            required property int index
            required property string name
            Component.onCompleted: {
                const a = root.sessionNames.slice(); a[index] = name; root.sessionNames = a;
            }
        }
    }
    readonly property string sessionName: sessionNames[sessionIndex] || ""

    // ── login ──
    property string message: ""
    property bool busy: false
    function doLogin() {
        if (busy) return;
        busy = true;
        message = "";
        sddm.login(userName, passwordBox.text, sessionIndex);
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.message = "Неверный пароль";
            passwordBox.text = "";
            passwordBox.forceActiveFocus();
            shake.restart();
            msgTimer.restart();
        }
        function onLoginSucceeded() {
            root.busy = false;
        }
    }
    Timer { id: msgTimer; interval: 3500; onTriggered: root.message = "" }

    property date now: new Date()
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.now = new Date()
    }
    readonly property int hour: now.getHours()
    readonly property string greeting: hour < 5 ? "доброй ночи" : hour < 12 ? "доброе утро"
                                     : hour < 18 ? "добрый день" : hour < 23 ? "добрый вечер" : "доброй ночи"
    readonly property var jpDays: ["日曜日", "月曜日", "火曜日", "水曜日", "木曜日", "金曜日", "土曜日"]
    readonly property var jpMonths: ["睦月", "如月", "弥生", "卯月", "皐月", "水無月", "文月", "葉月", "長月", "神無月", "霜月", "師走"]
    readonly property string jpLine: jpDays[now.getDay()] + "・" + jpMonths[now.getMonth()]

    // ────────────────────────────── background ──────────────────────────────
    Rectangle { anchors.fill: parent; color: "#1b1621" }

    Item {
        id: bgSource
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Image {
            anchors.fill: parent
            source: "assets/bg.jpg"   // first frame of bg.mp4
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
        }
        VideoOutput {
            id: videoOut
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            opacity: player.playbackState === MediaPlayer.PlayingState ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 600 } }
        }
        MediaPlayer {
            id: player
            source: Qt.resolvedUrl("assets/bg.mp4")
            videoOutput: videoOut
            loops: MediaPlayer.Infinite
            onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia) play()
            Component.onCompleted: play()
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: bgSource
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: 0.6
        brightness: -0.18
        saturation: 0.12
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0.07, 0.04, 0.09, 0.50) }
            GradientStop { position: 0.45; color: Qt.rgba(0.07, 0.04, 0.09, 0.10) }
            GradientStop { position: 1.0; color: Qt.rgba(0.07, 0.04, 0.09, 0.25) }
        }
    }

    // fade the whole UI in
    Item {
        id: ui
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: fadeIn.start()
        NumberAnimation { id: fadeIn; target: ui; property: "opacity"; to: 1; duration: 800; easing.type: Easing.OutCubic }

        // ─────────── left block ───────────
        ColumnLayout {
            x: 120
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -40
            spacing: 0

            Text {
                Layout.leftMargin: 10
                text: root.jpLine
                color: root.pink
                font { family: root.jpFamily; pixelSize: 24; weight: Font.DemiBold; letterSpacing: 6 }
                style: Text.Raised
                styleColor: Qt.rgba(0.1, 0.05, 0.12, 0.45)
            }

            Item {
                Layout.topMargin: -6
                implicitWidth: clockCol.implicitWidth
                implicitHeight: clockCol.implicitHeight

                ColumnLayout {
                    id: clockCol
                    visible: false
                    layer.enabled: true
                    spacing: -18
                    Text {
                        text: Qt.formatTime(root.now, "HH:mm")
                        color: "white"
                        font { family: root.fontFamily; pixelSize: 160; weight: Font.Black; features: ({ "tnum": 1 }) }
                    }
                    Text {
                        Layout.leftMargin: 8
                        text: root.ru.toString(root.now, "dddd, d MMMM")
                        color: "white"
                        font { family: root.fontFamily; pixelSize: 30; weight: Font.ExtraBold }
                    }
                }
                MultiEffect {
                    x: clockCol.x; y: clockCol.y + 4; width: clockCol.width; height: clockCol.height
                    source: clockCol
                    colorization: 1
                    colorizationColor: "#2a1428"
                    brightness: -0.85
                    blurEnabled: true
                    blurMax: 32
                    autoPaddingEnabled: false
                    blur: 0.5
                    opacity: 0.8
                }
                GE.LinearGradient {
                    x: clockCol.x; y: clockCol.y; width: clockCol.width; height: clockCol.height
                    source: clockCol
                    start: Qt.point(0, 0)
                    end: Qt.point(clockCol.width * 0.25, clockCol.height)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.lavender }
                        GradientStop { position: 0.5; color: root.pink }
                        GradientStop { position: 1.0; color: root.peach }
                    }
                }
            }

            RowLayout {
                Layout.leftMargin: 10
                Layout.topMargin: 14
                spacing: 16
                InfoItem { visible: sddm.hostName.length > 0; glyph: "laptop"; value: sddm.hostName }
                InfoItem {
                    visible: battery.hasInternalBatteries
                    glyph: battery.pluggedIn ? "zap" : "battery"
                    value: battery.percent + "%"
                }
            }
        }

        // ─────────── right: login card ───────────
        Item {
            id: loginBox
            width: 450
            height: loginCol.implicitHeight + 64
            x: parent.width * 0.68 - width / 2
            y: (parent.height - height) / 2 + 10
            transform: Translate { id: shakeT; x: 0 }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeT; property: "x"; to: -18; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: 16; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: -12; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: 8; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 60 }
            }

            RectangularShadow {
                anchors.fill: parent
                radius: 26
                blur: 48
                offset.y: 12
                color: Qt.rgba(0.05, 0.02, 0.07, 0.55)
            }
            GlassPanel {
                anchors.fill: parent
                radius: 26
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 40; rightMargin: 40 }
                    height: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.2; color: root.lavender }
                        GradientStop { position: 0.5; color: root.pink }
                        GradientStop { position: 0.8; color: root.peach }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
                Text {
                    anchors { right: parent.right; top: parent.top; rightMargin: 22; topMargin: 10 }
                    text: "狐"
                    color: root.lavender
                    opacity: 0.06
                    font { family: root.jpFamily; pixelSize: 96; weight: Font.Bold }
                }
            }

            ColumnLayout {
                id: loginCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 32 }
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 20

                    Avatar {
                        size: 96
                        source: !root.userIcon ? "" : (root.userIcon.indexOf("://") > 0 ? root.userIcon : "file://" + root.userIcon)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        RowLayout {
                            spacing: 6
                            Text {
                                text: root.greeting + ","
                                color: root.textDim
                                font { family: root.fontFamily; pixelSize: 16; weight: Font.Bold }
                            }
                            Item { Layout.fillWidth: true }
                            // switch user (only when there are several)
                            IconButton {
                                visible: userRepeater.count > 1
                                size: 26; flat: true; glyph: "chevron-left"
                                onClicked: root.nextUser(-1)
                            }
                            IconButton {
                                visible: userRepeater.count > 1
                                size: 26; flat: true; glyph: "chevron-right"
                                onClicked: root.nextUser(1)
                            }
                        }
                        GradientName {
                            text: root.userRealName || root.userName
                            pixelSize: 40
                        }
                        // session pill — click to switch session
                        AbstractButton {
                            id: sessionPill
                            Layout.topMargin: 6
                            implicitWidth: sessRow.implicitWidth + 22
                            implicitHeight: 26
                            hoverEnabled: true
                            focusPolicy: Qt.TabFocus
                            onClicked: if (sessionRepeater.count > 1) root.sessionIndex = (root.sessionIndex + 1) % sessionRepeater.count
                            background: Rectangle {
                                radius: 13
                                color: sessionPill.hovered ? Qt.rgba(0.96, 0.68, 0.83, 0.24) : Qt.rgba(0.96, 0.68, 0.83, 0.14)
                                border.width: sessionPill.visualFocus ? 2 : 1
                                border.color: Qt.rgba(0.96, 0.68, 0.83, sessionPill.visualFocus ? 0.9 : 0.30)
                            }
                            contentItem: Item {
                                RowLayout {
                                    id: sessRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Ico { name: "monitor"; size: 13; color: root.pink }
                                    Text {
                                        text: root.sessionName
                                        color: root.pink
                                        font { family: root.fontFamily; pixelSize: 13; weight: Font.Bold }
                                    }
                                    Ico {
                                        visible: sessionRepeater.count > 1
                                        name: "chevron-right"; size: 12; color: root.pink
                                    }
                                }
                            }
                        }
                    }
                }

                // password field
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    implicitHeight: 54
                    radius: 20
                    color: root.well
                    border.width: passwordBox.activeFocus ? 2 : 1
                    border.color: passwordBox.activeFocus ? root.pink : root.stroke
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    Ico {
                        id: lockIco
                        anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                        name: "lock"; size: 18
                        color: passwordBox.activeFocus ? root.pink : root.textDim
                    }
                    TextField {
                        id: passwordBox
                        anchors {
                            left: lockIco.right; right: eyeBtn.left; verticalCenter: parent.verticalCenter
                            leftMargin: 8; rightMargin: 4
                        }
                        focus: true
                        enabled: !root.busy
                        background: null
                        color: root.textMain
                        placeholderText: "Пароль"
                        placeholderTextColor: root.textDim
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        selectionColor: root.pink
                        selectedTextColor: "#1b1621"
                        font {
                            family: root.fontFamily
                            pixelSize: 17; weight: Font.Bold
                            letterSpacing: echoMode === TextInput.Password && text.length ? 3 : 0
                        }
                        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        onAccepted: root.doLogin()
                        Keys.onPressed: event => {
                            if (text.length === 0 && event.key === Qt.Key_Left) { root.nextUser(-1); event.accepted = true }
                            if (text.length === 0 && event.key === Qt.Key_Right) { root.nextUser(1); event.accepted = true }
                        }
                        Component.onCompleted: forceActiveFocus()
                    }
                    IconButton {
                        id: eyeBtn
                        anchors { right: unlockButton.left; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                        size: 36
                        flat: true
                        glyph: passwordBox.echoMode === TextInput.Password ? "eye" : "eye-off"
                        visible: passwordBox.text.length > 0
                        onClicked: passwordBox.echoMode = (passwordBox.echoMode === TextInput.Password ? TextInput.Normal : TextInput.Password)
                    }
                    IconButton {
                        id: unlockButton
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 7 }
                        size: 40
                        accent: true
                        glyph: "arrow-right"
                        Accessible.name: "Войти"
                        onClicked: root.doLogin()
                        // spinner ring while logging in
                        Rectangle {
                            anchors.fill: parent; anchors.margins: -4
                            radius: width / 2
                            color: "transparent"
                            border.width: 2
                            border.color: root.peach
                            visible: root.busy
                            opacity: 0.8
                            RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: root.busy }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    visible: text.length > 0
                    wrapMode: Text.WordWrap
                    color: root.peach
                    font { family: root.fontFamily; pixelSize: 14; weight: Font.Bold }
                    text: {
                        const parts = [];
                        if (capsLockState.locked) parts.push("Caps Lock включён");
                        if (root.message) parts.push(root.message);
                        return parts.join(" • ");
                    }
                }

                RowLayout {
                    Layout.leftMargin: 4
                    Layout.topMargin: 2
                    spacing: 8
                    Keycap { label: "Enter" }
                    Text { text: "войти"; color: root.textDim; font { family: root.fontFamily; pixelSize: 13; weight: Font.Bold } }
                    Item { implicitWidth: 10; visible: userRepeater.count > 1 }
                    Keycap { label: "← →"; visible: userRepeater.count > 1 }
                    Text {
                        visible: userRepeater.count > 1
                        text: "пользователь"; color: root.textDim
                        font { family: root.fontFamily; pixelSize: 13; weight: Font.Bold }
                    }
                }
            }
        }

        // ─────────── bottom bar ───────────
        RowLayout {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 22 }
            spacing: 10

            GlassChip {
                glyph: "globe"
                visible: keyboard.layouts.length > 1
                label: keyboard.layouts.length > 0 ? (keyboard.layouts[keyboard.currentLayout] ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : "") : ""
                onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
            }

            Item { Layout.fillWidth: true }

            GlassChip {
                glyph: "moon"; label: "Сон"
                visible: sddm.canSuspend
                onClicked: sddm.suspend()
            }
            GlassChip {
                glyph: "snowflake"; label: "Гибернация"
                visible: sddm.canHibernate
                onClicked: sddm.hibernate()
            }
            GlassChip {
                glyph: "reboot"; label: "Перезагрузка"
                visible: sddm.canReboot
                onClicked: sddm.reboot()
            }
            GlassChip {
                glyph: "power"; label: "Выключение"
                visible: sddm.canPowerOff
                onClicked: sddm.powerOff()
            }
        }
    }

    // ────────────────────────────── components ──────────────────────────────

    component Ico: Item {
        id: ico
        property string name
        property int size: 20
        property color color: root.textMain
        implicitWidth: size
        implicitHeight: size
        Image {
            id: icoImg
            anchors.fill: parent
            source: ico.name ? Qt.resolvedUrl("icons/" + ico.name + ".svg") : ""
            sourceSize: Qt.size(ico.size * 2, ico.size * 2)
            smooth: true
            visible: false
        }
        GE.ColorOverlay {
            anchors.fill: icoImg
            source: icoImg
            color: ico.color
        }
    }

    component RoundedImage: Item {
        id: ri
        property alias source: riImg.source
        property real radius: width / 2
        readonly property bool ready: riImg.status === Image.Ready
        Image {
            id: riImg
            anchors.fill: parent
            visible: false
            asynchronous: true
            smooth: true
            mipmap: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(ri.width * 2, ri.height * 2)
        }
        Rectangle {
            id: riMask
            anchors.fill: parent
            radius: ri.radius
            antialiasing: true
            visible: false
        }
        GE.OpacityMask {
            anchors.fill: parent
            source: riImg
            maskSource: riMask
            visible: ri.ready
            cached: false
        }
    }

    component GlassPanel: Rectangle {
        radius: 20
        color: root.glass
        border.width: 1
        border.color: root.stroke
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 0.4; color: "transparent" }
            }
        }
    }

    component InfoItem: RowLayout {
        id: ii
        property string glyph
        property string value
        spacing: 6
        Ico { name: ii.glyph; size: 16; color: root.pink }
        Text {
            text: ii.value
            color: root.textMain
            font { family: root.fontFamily; pixelSize: 16; weight: Font.Bold; features: ({ "tnum": 1 }) }
            style: Text.Raised
            styleColor: Qt.rgba(0.1, 0.05, 0.12, 0.35)
        }
    }

    component Keycap: Rectangle {
        id: kc
        property string label
        implicitWidth: kcText.implicitWidth + 16
        implicitHeight: 22
        radius: 6
        color: Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 2; rightMargin: 2 }
            height: 2; radius: 1
            color: Qt.rgba(1, 1, 1, 0.10)
        }
        Text {
            id: kcText
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: kc.label
            color: root.textMain
            font { family: root.fontFamily; pixelSize: 12; weight: Font.ExtraBold }
        }
    }

    component Avatar: Item {
        id: av
        property int size: 96
        property alias source: avImg.source
        implicitWidth: size
        implicitHeight: size

        RectangularShadow {
            anchors.fill: parent
            radius: width / 2
            blur: av.size * 0.3
            color: Qt.rgba(0.96, 0.68, 0.83, 0.40)
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.lavender }
                GradientStop { position: 0.5; color: root.pink }
                GradientStop { position: 1.0; color: root.peach }
            }
            RotationAnimation on rotation { from: 0; to: 360; duration: 8000; loops: Animation.Infinite }
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: 3
            radius: width / 2
            antialiasing: true
            color: "#241c2c"
        }
        RoundedImage {
            id: avImg
            anchors.fill: parent; anchors.margins: 5
        }
        Text {
            anchors.centerIn: parent
            visible: !avImg.ready
            text: "🦊"
            font { family: "Noto Color Emoji"; pixelSize: av.size * 0.45 }
        }
    }

    component GradientName: Item {
        id: gn
        property string text
        property int pixelSize: 40
        readonly property int glowPad: Math.round(pixelSize * 0.45)
        implicitWidth: nameText.implicitWidth - glowPad * 2
        implicitHeight: nameText.implicitHeight - glowPad * 2

        Text {
            id: nameText
            x: -gn.glowPad
            y: -gn.glowPad
            padding: gn.glowPad
            visible: false
            layer.enabled: true
            text: gn.text
            color: "white"
            font { family: root.nameFamily; pixelSize: gn.pixelSize }
        }
        MultiEffect {
            anchors.fill: nameText
            source: nameText
            autoPaddingEnabled: false
            colorization: 1
            colorizationColor: root.pink
            blurEnabled: true
            blurMax: 24
            blur: 0.8
            opacity: 0.45
        }
        GE.LinearGradient {
            anchors.fill: nameText
            source: nameText
            start: Qt.point(0, 0)
            end: Qt.point(nameText.width, nameText.height * 0.4)
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.lavender }
                GradientStop { position: 0.5; color: root.pink }
                GradientStop { position: 1.0; color: root.peach }
            }
        }
    }

    component IconButton: AbstractButton {
        id: ib
        property int size: 40
        property int iconSize: Math.round(size * 0.48)
        property bool accent: false
        property bool flat: false
        property string glyph
        implicitWidth: size
        implicitHeight: size
        focusPolicy: Qt.TabFocus
        hoverEnabled: true
        opacity: enabled ? 1 : 0.4
        scale: down ? 0.92 : (hovered && accent ? 1.06 : 1)
        Behavior on scale { NumberAnimation { duration: 120 } }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()

        background: Rectangle {
            radius: width / 2
            antialiasing: true
            color: ib.accent ? "transparent"
                 : ib.flat ? (ib.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                 : Qt.rgba(1, 1, 1, ib.hovered ? 0.14 : 0.07)
            border.width: ib.visualFocus ? 2 : (ib.flat || ib.accent ? 0 : 1)
            border.color: ib.visualFocus ? root.pink : root.stroke
            gradient: ib.accent ? ibGrad : null
            Gradient {
                id: ibGrad
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.lavender }
                GradientStop { position: 0.5; color: root.pink }
                GradientStop { position: 1.0; color: root.peach }
            }
        }
        contentItem: Item {
            Ico {
                anchors.centerIn: parent
                name: ib.glyph
                size: ib.iconSize
                color: ib.accent ? root.ink : (ib.hovered && ib.flat ? root.pink : root.textMain)
            }
        }
    }

    component GlassChip: AbstractButton {
        id: chip
        property string glyph
        property string label
        implicitHeight: 42
        implicitWidth: chipRow.implicitWidth + (label ? 32 : 24)
        focusPolicy: Qt.TabFocus
        hoverEnabled: true
        scale: down ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()

        background: Rectangle {
            radius: 16
            color: chip.hovered ? root.glassStrong : root.glass
            border.width: chip.visualFocus ? 2 : 1
            border.color: chip.visualFocus ? root.pink : (chip.hovered ? Qt.rgba(0.96, 0.68, 0.83, 0.45) : root.stroke)
            Behavior on border.color { ColorAnimation { duration: 150 } }
        }
        contentItem: Item {
            RowLayout {
                id: chipRow
                anchors.centerIn: parent
                spacing: 8
                Ico {
                    name: chip.glyph
                    size: 18
                    color: chip.hovered ? root.pink : root.textMain
                }
                Text {
                    visible: chip.label.length > 0
                    text: chip.label
                    color: root.textMain
                    font { family: root.fontFamily; pixelSize: 14; weight: Font.Bold }
                }
            }
        }
    }
}
