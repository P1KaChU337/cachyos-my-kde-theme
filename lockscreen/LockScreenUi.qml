/*
    Senko lock screen v4 (asymmetric) — based on the Plasma 6.8 LockScreenUi.qml
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>
    SPDX-License-Identifier: GPL-2.0-or-later

    Original is kept next to this file as LockScreenUi.qml.stock
    Icons in ./icons are line icons in the Lucide style (ISC).

    Left: clock, date, sensors line, player — never move.
    Right: login card, slides in when the UI wakes up.
*/

pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Qt5Compat.GraphicalEffects as GE

import org.kde.plasma.private.accessibility
import org.kde.plasma.private.battery
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.mpris as Mpris
import org.kde.ksysguard.sensors as Sensors
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import org.kde.ki18n

import org.kde.plasma.private.sessions

Item {
    id: lockScreenUi

    // ── palette (Senko Glass / Konsole Senko / desk clock) ──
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
    readonly property string fontFamily: "Nunito"
    readonly property string nameFamily: "Righteous"
    readonly property string jpFamily: "Noto Serif CJK JP"
    readonly property int leftX: 120

    readonly property bool act: lockScreenRoot.uiVisible
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    property bool expectingPrompt: false
    property bool showPrompt: false
    property bool passwordInputVisible: true
    property bool noPasswordMode: false
    property string pendingPassword

    function handleMessage(msg) {
        if (!msg) {
            return;
        }
        if (!root.notification) {
            root.notification += msg;
        } else if (root.notification.includes(msg)) {
            root.notificationRepeated();
        } else {
            root.notification += "\n" + msg
        }
        lockScreenRoot.uiVisible = true
    }

    function startLogin() {
        const password = passwordBox.text
        unlockButton.forceActiveFocus();
        if (authenticator.pamTimeout) {
            lockScreenUi.pendingPassword = password
            loginBox.enabled = false
        } else {
            authenticator.respond(password)
        }
    }

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) {
                return;
            }
            lockScreenUi.handleMessage("Неверный пароль");
            root.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            shake.restart();
        }
        function onSucceeded() {
            authenticator.stopAuthenticating()
            if (!lockScreenUi.expectingPrompt) {
                Qt.quit()
            }
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                lockScreenUi.noPasswordMode = true;
                noPassBtn.forceActiveFocus();
            }
        }
        function onInfoMessageChanged() { lockScreenUi.handleMessage(authenticator.infoMessage); }
        function onErrorMessageChanged() { lockScreenUi.handleMessage(authenticator.errorMessage); }
        function onPromptChanged() { lockScreenUi.handleMessage(authenticator.prompt); }
        function onPromptForSecretChanged() {
            passwordBox.echoMode = TextInput.Password;
            passwordBox.forceActiveFocus();
            if (lockScreenUi.showPrompt) {
                lockScreenUi.handleMessage(authenticator.promptForSecret);
            }
        }
        function onPamTimeoutChanged(): void {
            if (!authenticator.pamTimeout && lockScreenUi.pendingPassword.length > 0) {
                authenticator.respond(lockScreenUi.pendingPassword);
                lockScreenUi.pendingPassword = "";
                loginBox.enabled = true;
            }
        }
    }

    Connections {
        target: root
        function onClearPassword() {
            passwordBox.forceActiveFocus()
            passwordBox.text = "";
            passwordBox.text = Qt.binding(() => PasswordSync.password);
        }
        function onNotificationRepeated() {
            shake.restart();
        }
    }

    SessionManagement { id: sessionManagement }
    AccessibilityStatus { id: accessibilityStatus }
    BatteryControlModel { id: battery }
    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }
    Connections {
        target: sessionManagement
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }

    Sensors.Sensor { id: sCpuT; sensorId: "cpu/all/maximumTemperature"; updateRateLimit: 2000 }
    Sensors.Sensor { id: sCpu; sensorId: "cpu/all/usage"; updateRateLimit: 2000 }
    Sensors.Sensor { id: sGpu; sensorId: "gpu/gpu0/usage"; updateRateLimit: 2000 }
    Sensors.Sensor { id: sRam; sensorId: "memory/physical/usedPercent"; updateRateLimit: 2000 }

    property date now: new Date()
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: lockScreenUi.now = new Date()
    }
    readonly property int hour: now.getHours()
    readonly property string greeting: hour < 5 ? "доброй ночи" : hour < 12 ? "доброе утро"
                                     : hour < 18 ? "добрый день" : hour < 23 ? "добрый вечер" : "доброй ночи"
    readonly property var jpDays: ["日曜日", "月曜日", "火曜日", "水曜日", "木曜日", "金曜日", "土曜日"]
    readonly property var jpMonths: ["睦月", "如月", "弥生", "卯月", "皐月", "水無月", "文月", "葉月", "長月", "神無月", "霜月", "師走"]
    readonly property string jpLine: jpDays[now.getDay()] + "・" + jpMonths[now.getMonth()]

    // the greeter starts when the session gets locked
    readonly property date lockedAt: new Date()
    readonly property string lockedText: {
        const mins = Math.floor((now - lockedAt) / 60000);
        const since = "с " + Qt.formatTime(lockedAt, "HH:mm");
        if (mins < 1) return "заблокировано только что";
        if (mins < 60) return "заблокировано " + mins + " мин · " + since;
        return "заблокировано " + Math.floor(mins / 60) + " ч " + (mins % 60) + " мин · " + since;
    }

    // ────────────────────────────── background ──────────────────────────────
    // No opaque base here on purpose: while this QML loads, the greeter shows its own
    // wallpaper (kscreenlockerrc → bg-blur.jpg, a pre-blurred first frame), which looks
    // the same as the idle state below, so there is no black or "old wallpaper" flash.

    Item {
        id: bgSource
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("bg.jpg")   // first frame of bg.mp4 → seamless switch to video
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: lockScreenUi.width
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
            source: Qt.resolvedUrl("bg.mp4")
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
        // light blur while idle, stronger when the login card is shown
        blur: lockScreenUi.act ? 0.75 : 0.22
        brightness: lockScreenUi.act ? -0.22 : -0.10
        saturation: lockScreenUi.act ? 0.15 : 0.05
        Behavior on blur { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Behavior on brightness { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Behavior on saturation { NumberAnimation { duration: 450 } }
    }

    // darker on the left where the text lives
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0.07, 0.04, 0.09, 0.55) }
            GradientStop { position: 0.45; color: Qt.rgba(0.07, 0.04, 0.09, 0.10) }
            GradientStop { position: 1.0; color: Qt.rgba(0.07, 0.04, 0.09, 0.25) }
        }
    }

    // ────────────────────────────── UI ──────────────────────────────
    MouseArea {
        id: lockScreenRoot

        property bool uiVisible: false
        property bool seenPositionChange: false
        property bool blockUI: containsMouse && (passwordBox.text.length > 0 || lockScreenUi.noPasswordMode || Keyboards.KWinVirtualKeyboard.visible)

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        onPressed: uiVisible = true;
        onPositionChanged: {
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                passwordBox.forceActiveFocus();
            }
            if (blockUI) {
                fadeoutTimer.running = false;
            } else if (uiVisible) {
                fadeoutTimer.restart();
            }
            authenticator.startAuthenticating();
        }

        Timer {
            interval: 1000
            running: !authenticator.unlocked && parent.uiVisible
            repeat: true
            onTriggered: authenticator.startAuthenticating()
        }

        onBlockUIChanged: {
            if (blockUI) {
                fadeoutTimer.running = false;
                uiVisible = true;
            } else {
                fadeoutTimer.restart();
            }
        }
        ScreenLocker.ActiveScreenMonitor {
            lockscreenState: ScreenLocker.LockscreenState
            window: lockScreenRoot.Window.window
            onActiveChanged: {
                if (!active) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Keys.onEscapePressed: {
            if (uiVisible) {
                uiVisible = false;
                if (Keyboards.KWinVirtualKeyboard.visible) {
                    Keyboards.KWinVirtualKeyboard.active = false;
                }
                root.clearPassword();
            }
        }
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = false;
        }
        Timer {
            id: fadeoutTimer
            interval: 10000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    passwordBox.echoMode = TextInput.Password;
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer {
            id: notificationRemoveTimer
            interval: 3000
            onTriggered: root.notification = ""
        }

        opacity: 0
        Component.onCompleted: launchAnimation.start()
        NumberAnimation {
            id: launchAnimation
            target: lockScreenRoot; property: "opacity"
            from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic
        }

        // ─────────── left block: jp line, clock, date, sensors, player ───────────
        ColumnLayout {
            id: leftBlock
            x: lockScreenUi.leftX
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -40
            spacing: 0

            Text {
                Layout.leftMargin: 10
                text: lockScreenUi.jpLine
                color: lockScreenUi.pink
                font { family: lockScreenUi.jpFamily; pixelSize: 24; weight: Font.DemiBold; letterSpacing: 6 }
                style: Text.Raised
                styleColor: Qt.rgba(0.1, 0.05, 0.12, 0.45)
            }

            // gradient clock + date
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
                        text: Qt.formatTime(lockScreenUi.now, "HH:mm")
                        color: "white"
                        font { family: lockScreenUi.fontFamily; pixelSize: 160; weight: Font.Black; features: ({ "tnum": 1 }) }
                    }
                    Text {
                        Layout.leftMargin: 8
                        text: Qt.locale().toString(lockScreenUi.now, "dddd, d MMMM")
                        color: "white"
                        font { family: lockScreenUi.fontFamily; pixelSize: 30; weight: Font.ExtraBold }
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
                        GradientStop { position: 0.0; color: lockScreenUi.lavender }
                        GradientStop { position: 0.5; color: lockScreenUi.pink }
                        GradientStop { position: 1.0; color: lockScreenUi.peach }
                    }
                }
            }

            // sensors: one quiet line
            RowLayout {
                Layout.leftMargin: 10
                Layout.topMargin: 14
                spacing: 16
                SensorItem { glyph: "thermometer"; value: Math.round(sCpuT.value || 0) + "°" }
                SensorItem { glyph: "cpu"; value: Math.round(sCpu.value || 0) + "%" }
                SensorItem { glyph: "gpu"; value: Math.round(sGpu.value || 0) + "%" }
                SensorItem { glyph: "memory"; value: Math.round(sRam.value || 0) + "%" }
                SensorItem {
                    visible: battery.hasInternalBatteries
                    glyph: battery.pluggedIn ? "zap" : "battery"
                    value: battery.percent + "%"
                }
            }

            // player
            GlassPanel {
                id: mediaCard
                readonly property bool has: mediaRepeater.count > 0 && config.showMediaControls
                Layout.topMargin: 28
                Layout.leftMargin: 6
                implicitWidth: 440
                implicitHeight: 74
                radius: 20
                visible: has
                clip: true

                Repeater {
                    id: mediaRepeater
                    model: Mpris.MultiplexerModel { }

                    RowLayout {
                        id: mediaRow
                        required property var model
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12
                        enabled: model.canControl

                        Item {
                            Layout.preferredWidth: 54; Layout.preferredHeight: 54
                            Rectangle {
                                anchors.fill: parent; radius: 14
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: lockScreenUi.lavender }
                                    GradientStop { position: 1.0; color: lockScreenUi.pink }
                                }
                                Ico { anchors.centerIn: parent; name: "music"; size: 24; color: lockScreenUi.ink }
                            }
                            RoundedImage {
                                anchors.fill: parent
                                radius: 14
                                source: mediaRow.model.artUrl
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                color: lockScreenUi.textMain
                                font { family: lockScreenUi.fontFamily; pixelSize: 16; weight: Font.ExtraBold }
                                text: mediaRow.model.track.length > 0 ? mediaRow.model.track : "Без названия"
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                color: lockScreenUi.textDim
                                font { family: lockScreenUi.fontFamily; pixelSize: 13; weight: Font.Bold }
                                text: mediaRow.model.artist || mediaRow.model.identity
                            }
                        }

                        IconButton {
                            size: 34; flat: true; iconSize: 15
                            glyph: "skip-back"
                            enabled: mediaRow.model.canGoPrevious
                            onClicked: { fadeoutTimer.running = false; mediaRow.model.container.Previous() }
                        }
                        IconButton {
                            size: 44; accent: true; iconSize: 17
                            glyph: mediaRow.model.playbackStatus === Mpris.PlaybackStatus.Playing ? "pause" : "play"
                            onClicked: { fadeoutTimer.running = false; mediaRow.model.container.PlayPause() }
                        }
                        IconButton {
                            size: 34; flat: true; iconSize: 15
                            glyph: "skip-forward"
                            enabled: mediaRow.model.canGoNext
                            onClicked: { fadeoutTimer.running = false; mediaRow.model.container.Next() }
                        }
                    }
                }
            }
        }

        // idle hint at the very bottom
        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 26
            spacing: 8
            opacity: lockScreenUi.act ? 0 : hintPulse.value
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            Ico { name: "lock"; size: 15; color: lockScreenUi.textMain }
            Text {
                text: lockScreenUi.greeting + " · нажми любую клавишу"
                color: lockScreenUi.textMain
                font { family: lockScreenUi.fontFamily; pixelSize: 14; weight: Font.Bold }
            }
            QtObject {
                id: hintPulse
                property real value: 0.8
                SequentialAnimation on value {
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: 1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.8; duration: 1600; easing.type: Easing.InOutSine }
                }
            }
        }

        // ─────────── right: login card ───────────
        Item {
            id: loginBox
            width: 450
            height: loginCol.implicitHeight + 64
            readonly property real baseX: parent.width * 0.68 - width / 2
            x: baseX + (lockScreenUi.act ? 0 : 60)
            y: (parent.height - height) / 2 + 10
            opacity: lockScreenUi.act ? 1 : 0
            visible: opacity > 0
            Behavior on x { NumberAnimation { duration: 550; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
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
                visible: !lockScreenUi.softwareRendering
                anchors.fill: parent
                radius: 26
                blur: 48
                offset.y: 12
                color: Qt.rgba(0.05, 0.02, 0.07, 0.55)
            }
            GlassPanel {
                anchors.fill: parent
                radius: 26

                // gradient accent line on the top edge
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 40; rightMargin: 40 }
                    height: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.2; color: lockScreenUi.lavender }
                        GradientStop { position: 0.5; color: lockScreenUi.pink }
                        GradientStop { position: 0.8; color: lockScreenUi.peach }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // faint 狐 (fox) watermark in the corner
                Text {
                    anchors { right: parent.right; top: parent.top; rightMargin: 22; topMargin: 10 }
                    text: "狐"
                    color: lockScreenUi.lavender
                    opacity: 0.09
                    font { family: lockScreenUi.jpFamily; pixelSize: 96; weight: Font.Bold }
                }
            }

            ColumnLayout {
                id: loginCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 32 }
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 20
                    Item {
                        implicitWidth: 96; implicitHeight: 96
                        Avatar { anchors.fill: parent; size: 96 }
                        // lock badge
                        Rectangle {
                            anchors { right: parent.right; bottom: parent.bottom; rightMargin: -2; bottomMargin: -2 }
                            width: 32; height: 32; radius: 16
                            antialiasing: true
                            color: "#241c2c"
                            Rectangle {
                                anchors.fill: parent; anchors.margins: 3
                                radius: width / 2
                                antialiasing: true
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: lockScreenUi.pink }
                                    GradientStop { position: 1.0; color: lockScreenUi.peach }
                                }
                                Ico { anchors.centerIn: parent; name: "lock"; size: 14; color: lockScreenUi.ink }
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: lockScreenUi.greeting + ","
                            color: lockScreenUi.textDim
                            font { family: lockScreenUi.fontFamily; pixelSize: 16; weight: Font.Bold }
                        }
                        GradientName {
                            family: lockScreenUi.nameFamily
                            pixelSize: 40
                        }
                        // "locked · N min" pill
                        Rectangle {
                            Layout.topMargin: 6
                            implicitWidth: lockedRow.implicitWidth + 20
                            implicitHeight: 26
                            radius: 13
                            color: Qt.rgba(0.96, 0.68, 0.83, 0.14)
                            border.width: 1
                            border.color: Qt.rgba(0.96, 0.68, 0.83, 0.30)
                            RowLayout {
                                id: lockedRow
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 7; height: 7; radius: 4
                                    color: lockScreenUi.pink
                                    SequentialAnimation on opacity {
                                        loops: Animation.Infinite
                                        running: lockScreenUi.act
                                        NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                                    }
                                }
                                Text {
                                    text: lockScreenUi.lockedText
                                    color: lockScreenUi.pink
                                    font { family: lockScreenUi.fontFamily; pixelSize: 13; weight: Font.Bold }
                                }
                            }
                        }
                    }
                }

                // password field
                Rectangle {
                    id: field
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    implicitHeight: 54
                    radius: 20
                    visible: lockScreenUi.passwordInputVisible && !lockScreenUi.noPasswordMode
                    color: lockScreenUi.well
                    border.width: passwordBox.activeFocus ? 2 : 1
                    border.color: passwordBox.activeFocus ? lockScreenUi.pink : lockScreenUi.stroke
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    Ico {
                        id: lockIco
                        anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                        name: "lock"; size: 18
                        color: passwordBox.activeFocus ? lockScreenUi.pink : lockScreenUi.textDim
                    }

                    TextField {
                        id: passwordBox
                        anchors {
                            left: lockIco.right; right: eyeBtn.left; verticalCenter: parent.verticalCenter
                            leftMargin: 8; rightMargin: 4
                        }
                        focus: true
                        background: null
                        color: lockScreenUi.textMain
                        placeholderText: "Пароль"
                        placeholderTextColor: lockScreenUi.textDim
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        selectionColor: lockScreenUi.pink
                        selectedTextColor: "#1b1621"
                        font {
                            family: lockScreenUi.fontFamily
                            pixelSize: 17; weight: Font.Bold
                            letterSpacing: echoMode === TextInput.Password && text.length ? 3 : 0
                        }
                        cursorVisible: activeFocus
                        text: PasswordSync.password
                        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        onTextEdited: lockScreenRoot.uiVisible = true
                        onAccepted: {
                            if (lockScreenRoot.uiVisible) {
                                lockScreenUi.startLogin();
                            }
                        }
                    }
                    Binding {
                        target: PasswordSync
                        property: "password"
                        value: passwordBox.text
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
                        Accessible.name: "Разблокировать"
                        onClicked: lockScreenUi.startLogin()
                    }
                }

                // no-password unlock
                AbstractButton {
                    id: noPassBtn
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    implicitHeight: 54
                    visible: lockScreenUi.noPasswordMode
                    onClicked: Qt.quit()
                    Keys.onReturnPressed: Qt.quit()
                    Keys.onEnterPressed: Qt.quit()
                    background: Rectangle {
                        radius: 20
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: lockScreenUi.lavender }
                            GradientStop { position: 0.5; color: lockScreenUi.pink }
                            GradientStop { position: 1.0; color: lockScreenUi.peach }
                        }
                    }
                    contentItem: Text {
                        text: "Разблокировать"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: lockScreenUi.ink
                        font { family: lockScreenUi.fontFamily; pixelSize: 17; weight: Font.ExtraBold }
                    }
                }

                // authenticator types (password / fingerprint / smartcard)
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    visible: authenticationTypeRepeater.count > 1
                    spacing: 8

                    Repeater {
                        id: authenticationTypeRepeater
                        model: ScreenLocker.AuthenticatorModel

                        delegate: IconButton {
                            required property int type
                            required property string iconName
                            required property bool passwordField
                            required property bool expectingPrompt
                            required property string tooltip
                            required property bool showPrompt
                            required property bool functional

                            size: 38
                            glyph: iconName.indexOf("finger") >= 0 ? "fingerprint"
                                 : iconName.indexOf("card") >= 0 ? "lock" : "keyboard"
                            checked: authenticator.authenticator === type
                            enabled: functional
                            Accessible.name: tooltip
                            Component.onCompleted: {
                                if (checked) {
                                    clicked()
                                }
                            }
                            onFunctionalChanged: {
                                if (functional) {
                                    return
                                }
                                root.notification = ""
                                lockScreenUi.passwordInputVisible = false
                                lockScreenUi.handleMessage(KI18n.i18ndc(
                                    "plasma_shell_org.kde.plasma.desktop",
                                    "@info:status",
                                    "This authentication method is not functioning correctly. Please try another method, and check your system configuration."))
                            }
                            onClicked: {
                                authenticator.authenticator = type
                                root.notification = ""
                                lockScreenUi.passwordInputVisible = passwordField
                                lockScreenUi.expectingPrompt = expectingPrompt
                                lockScreenUi.showPrompt = showPrompt
                            }
                        }
                    }
                }

                // messages (caps lock, wrong password, prompts)
                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    visible: text.length > 0
                    wrapMode: Text.WordWrap
                    color: lockScreenUi.peach
                    font { family: lockScreenUi.fontFamily; pixelSize: 14; weight: Font.Bold }
                    textFormat: Text.PlainText
                    text: {
                        const parts = [];
                        if (capsLockState.locked) {
                            parts.push("Caps Lock включён");
                        }
                        if (accessibilityStatus.slowKeysEnabled) {
                            parts.push(i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Slow Keys are enabled"));
                        }
                        if (root.notification) {
                            parts.push(root.notification);
                        }
                        return parts.join(" • ");
                    }
                }

                // keycap hints
                RowLayout {
                    Layout.leftMargin: 4
                    Layout.topMargin: 2
                    spacing: 8
                    Keycap { label: "Enter" }
                    Text { text: "войти"; color: lockScreenUi.textDim; font { family: lockScreenUi.fontFamily; pixelSize: 13; weight: Font.Bold } }
                    Item { implicitWidth: 10 }
                    Keycap { label: "Esc" }
                    Text { text: "скрыть"; color: lockScreenUi.textDim; font { family: lockScreenUi.fontFamily; pixelSize: 13; weight: Font.Bold } }
                }
            }
        }

        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Kirigami.Units.gridUnit
            }
        }

        // ─────────── bottom bar ───────────
        RowLayout {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 22 }
            spacing: 10
            opacity: lockScreenUi.act ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 350 } }

            GlassChip {
                glyph: "keyboard"
                Accessible.name: "Экранная клавиатура"
                checked: Keyboards.KWinVirtualKeyboard.visible
                onClicked: {
                    if (Keyboards.KWinVirtualKeyboard.visible) {
                        Keyboards.KWinVirtualKeyboard.active = false;
                    } else {
                        passwordBox.forceActiveFocus();
                        Keyboards.KWinVirtualKeyboard.forceActivate();
                    }
                }
            }
            GlassChip {
                glyph: "globe"
                label: keyboardLayoutSwitcher.layoutNames.shortName.toUpperCase()
                visible: keyboardLayoutSwitcher.hasMultipleKeyboardLayouts
                onClicked: keyboardLayoutSwitcher.keyboardLayout.switchToNextLayout()
                PW.KeyboardLayoutSwitcher {
                    id: keyboardLayoutSwitcher
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                }
            }

            Item { Layout.fillWidth: true }

            GlassChip {
                glyph: "moon"
                label: "Сон"
                visible: sessionManagement.canSuspend
                onClicked: sessionManagement.suspend()
            }
            GlassChip {
                glyph: "snowflake"
                label: "Гибернация"
                visible: sessionManagement.canHibernate
                onClicked: sessionManagement.hibernate()
            }
            GlassChip {
                glyph: "users"
                label: "Сменить пользователя"
                visible: sessionManagement.canSwitchUser
                onClicked: sessionManagement.switchUser()
            }
        }
    }

    // ────────────────────────────── components ──────────────────────────────

    component Ico: Item {
        id: ico
        property string name
        property int size: 20
        property color color: lockScreenUi.textMain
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

    // image clipped to a rounded rect / circle with anti-aliased edges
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
        color: lockScreenUi.glass
        border.width: 1
        border.color: lockScreenUi.stroke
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

    component Keycap: Rectangle {
        id: kc
        property string label
        implicitWidth: kcText.implicitWidth + 16
        implicitHeight: 22
        radius: 6
        color: Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)
        // bottom "key depth"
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
            color: lockScreenUi.textMain
            font { family: lockScreenUi.fontFamily; pixelSize: 12; weight: Font.ExtraBold }
        }
    }

    component SensorItem: RowLayout {
        id: si
        property string glyph
        property string value
        spacing: 6
        Ico { name: si.glyph; size: 16; color: lockScreenUi.pink }
        Text {
            text: si.value
            color: lockScreenUi.textMain
            font { family: lockScreenUi.fontFamily; pixelSize: 16; weight: Font.Bold; features: ({ "tnum": 1 }) }
            style: Text.Raised
            styleColor: Qt.rgba(0.1, 0.05, 0.12, 0.35)
        }
    }

    component Avatar: Item {
        id: av
        property int size: 96
        implicitWidth: size
        implicitHeight: size

        // soft pink glow
        RectangularShadow {
            anchors.fill: parent
            radius: width / 2
            blur: av.size * 0.3
            color: Qt.rgba(0.96, 0.68, 0.83, 0.40)
            visible: !lockScreenUi.softwareRendering
        }
        // rotating gradient ring
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: lockScreenUi.lavender }
                GradientStop { position: 0.5; color: lockScreenUi.pink }
                GradientStop { position: 1.0; color: lockScreenUi.peach }
            }
            RotationAnimation on rotation {
                from: 0; to: 360; duration: 8000; loops: Animation.Infinite
                running: lockScreenUi.act
            }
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
            source: kscreenlocker_userImage !== ""
                    ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/")
                    : ""
        }
        Text {
            anchors.centerIn: parent
            visible: !avImg.ready
            text: "🦊"
            font { family: "Noto Color Emoji"; pixelSize: av.size * 0.45 }
        }
    }

    // user name painted with the lavender→pink→peach gradient + soft glow
    component GradientName: Item {
        id: gn
        property string family: lockScreenUi.nameFamily
        property int pixelSize: 40
        property int weight: Font.Normal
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
            text: kscreenlocker_userName
            color: "white"
            font { family: gn.family; pixelSize: gn.pixelSize; weight: gn.weight }
        }
        MultiEffect {
            anchors.fill: nameText
            source: nameText
            autoPaddingEnabled: false
            colorization: 1
            colorizationColor: lockScreenUi.pink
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
                GradientStop { position: 0.0; color: lockScreenUi.lavender }
                GradientStop { position: 0.5; color: lockScreenUi.pink }
                GradientStop { position: 1.0; color: lockScreenUi.peach }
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
                 : ib.checked ? Qt.rgba(0.96, 0.68, 0.83, 0.28)
                 : ib.flat ? (ib.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                 : Qt.rgba(1, 1, 1, ib.hovered ? 0.14 : 0.07)
            border.width: ib.visualFocus ? 2 : (ib.flat || ib.accent ? 0 : 1)
            border.color: ib.visualFocus ? lockScreenUi.pink : lockScreenUi.stroke
            gradient: ib.accent ? ibGrad : null
            Gradient {
                id: ibGrad
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: lockScreenUi.lavender }
                GradientStop { position: 0.5; color: lockScreenUi.pink }
                GradientStop { position: 1.0; color: lockScreenUi.peach }
            }
        }
        contentItem: Item {
            Ico {
                anchors.centerIn: parent
                name: ib.glyph
                size: ib.iconSize
                color: ib.accent ? lockScreenUi.ink : (ib.hovered && ib.flat ? lockScreenUi.pink : lockScreenUi.textMain)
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
            color: chip.checked ? Qt.rgba(0.96, 0.68, 0.83, 0.25) : (chip.hovered ? lockScreenUi.glassStrong : lockScreenUi.glass)
            border.width: chip.visualFocus ? 2 : 1
            border.color: chip.visualFocus ? lockScreenUi.pink : (chip.hovered ? Qt.rgba(0.96, 0.68, 0.83, 0.45) : lockScreenUi.stroke)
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
                    color: chip.hovered ? lockScreenUi.pink : lockScreenUi.textMain
                }
                Text {
                    visible: chip.label.length > 0
                    text: chip.label
                    color: lockScreenUi.textMain
                    font { family: lockScreenUi.fontFamily; pixelSize: 14; weight: Font.Bold }
                }
            }
        }
    }
}
