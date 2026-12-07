/*
    qsbar lock screen: big centred clock over the live desktop wallpaper, weather + music pills,
    and an avatar / password pill / sleep + switch-user buttons when you move the mouse or type.

    The unlocking logic (authenticator handling, heartbeat, fade-out, Esc) is KDE's own
    LockScreenUi.qml from plasma-workspace 6.8, kept as it was; only what you see is new.
    Look and data come from ~/.cache/qsbar/lockdata.qml, which the Quickshell bar writes
    (services/LockData.qml). Without that file it falls back to the campfire colours and the
    lock-screen wallpaper set in System Settings.

    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtCore
import QtQml
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Effects
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.accessibility
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker
import org.kde.ki18n

import org.kde.plasma.private.sessions
import org.kde.breeze.components

Item {
    id: lockScreenUi

    // ── Look (from the bar's lockdata.qml; campfire colours if it's missing) ──
    readonly property var d: dataLoader.item ? dataLoader.item.d : ({})
    readonly property color cText: d.text ?? "#ece3c4"
    readonly property color cDim: d.textDim ?? "#a89f86"
    readonly property color cAccent: d.accent ?? "#f0b35a"
    readonly property color cAccentAlt: d.accentAlt ?? "#c8613a"
    readonly property color cAccentText: d.accentText ?? "#1a1408"
    readonly property color cPanel: d.panelBg ?? "#0b120e"
    readonly property color cBorder: d.pillBorder ?? "#3a3a2a"
    readonly property string fontName: d.font ?? "JetBrainsMono Nerd Font"
    readonly property bool use24h: d.use24h ?? true
    function glyph(cp) { return String.fromCodePoint(cp); }

    Loader {
        id: dataLoader
        property int rev: 0
        readonly property string file: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/qsbar/lockdata.qml"
        source: file + "?r=" + rev      // the query makes a reload really re-read the file
        Timer { interval: 5 * 60 * 1000; running: true; repeat: true; onTriggered: dataLoader.rev++ }
    }

    // ── KDE's lock logic (unchanged) ──
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    property bool expectingPrompt: false
    property bool showPrompt: false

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

    property string pendingPassword

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) { // if this is coming from the noninteractive authenticators
                return;
            }
            const msg = i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Unlocking failed");
            lockScreenUi.handleMessage(msg);
            root.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            rejectPasswordAnimation.start();
        }

        function onSucceeded() {
            // This is important. It stops the all pending authentication processes, preventing timeouts etc.
            authenticator.stopAuthenticating()

            if (!lockScreenUi.expectingPrompt) {
                Qt.quit()
            }
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                mainStack.replace(null, Qt.resolvedUrl("NoPasswordUnlock.qml"),
                    {
                        userListModel: users
                    },
                    QQC2.StackView.Immediate,
                );
                mainStack.forceActiveFocus();
            }
        }

        function onInfoMessageChanged() {
            lockScreenUi.handleMessage(authenticator.infoMessage);
        }

        function onErrorMessageChanged() {
            lockScreenUi.handleMessage(authenticator.errorMessage);
        }

        function onPromptChanged() {
            lockScreenUi.handleMessage(authenticator.prompt);
        }
        function onPromptForSecretChanged() {
            mainBlock.showPassword = false;
            mainBlock.mainPasswordBox.forceActiveFocus();
            if (lockScreenUi.showPrompt) {
                lockScreenUi.handleMessage(authenticator.promptForSecret);
            }
        }
    }

    SessionManagement {
        id: sessionManagement
    }

    AccessibilityStatus {
        id: accessibilityStatus
    }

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

    RejectPasswordAnimation {
        id: rejectPasswordAnimation
        target: passwordPill
    }

    ListModel {
        id: users
        Component.onCompleted: {
            users.append({
                name: kscreenlocker_userName,
                realName: kscreenlocker_userName,
                icon: kscreenlocker_userImage !== ""
                      ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/")
                      : "",
            })
        }
    }

    MouseArea {
        id: lockScreenRoot

        property bool uiVisible: false
        property bool seenPositionChange: false

        // ── OLED care ──
        // Drift: everything on top of the wallpaper wanders a few pixels in a slow figure-8
        // (whole pixels only, so text stays sharp), so no pixel shows the same thing for long.
        property real driftT: 0
        NumberAnimation on driftT { from: 0; to: 2 * Math.PI; duration: 8 * 60 * 1000; loops: Animation.Infinite }
        readonly property int dx: Math.round(20 * Math.sin(driftT))
        readonly property int dy: Math.round(14 * Math.sin(2 * driftT))
        // Doze: 20 s untouched with the prompt hidden -> only a dim clock over a darker wallpaper.
        // (The screen itself turns off after 60 s locked: powerdevilrc TurnOffDisplayIdleTimeoutWhenLockedSec.)
        property bool dozing: false
        function wake() { dozing = false; dozeTimer.restart(); }
        Timer { id: dozeTimer; interval: 20000; running: !lockScreenRoot.uiVisible; onTriggered: lockScreenRoot.dozing = true }
        property bool blockUI: containsMouse && (mainStack.depth > 1 || mainBlock.mainPasswordBox.text.length > 0 || Keyboards.KWinVirtualKeyboard.visible)

        x: parent.x
        y: parent.y
        width: parent.width
        height: parent.height
        hoverEnabled: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        onPressed: { wake(); uiVisible = true; }
        onPositionChanged: {
            if (seenPositionChange) wake();
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                dataLoader.rev++;        // fresh weather / wallpaper when you come back
            }

            if (blockUI) {
                fadeoutTimer.running = false;
            } else if (uiVisible) {
                fadeoutTimer.restart();
            }
            authenticator.startAuthenticating();
        }

        Timer { // heart beat keeping the backend active for as long as we are in visible state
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
            id: activeScreenMonitor
            lockscreenState: ScreenLocker.LockscreenState
            window: lockScreenRoot.Window.window
            onActiveChanged: {
                if(!active) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Keys.onEscapePressed: {
            // If the escape key is pressed, kscreenlocker will turn off the screen.
            // We do not want to show the password prompt in this case.
            if (uiVisible) {
                uiVisible = false;
                if (Keyboards.KWinVirtualKeyboard.visible) {
                    Keyboards.KWinVirtualKeyboard.active = false;
                }
                root.clearPassword();
            }
        }
        Keys.onPressed: event => {
            wake();
            uiVisible = true;
            event.accepted = false;
        }
        Timer {
            id: fadeoutTimer
            interval: 10000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    mainBlock.showPassword = false;
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer {
            id: notificationRemoveTimer
            interval: 3000
            onTriggered: root.notification = ""
        }

        PropertyAnimation {
            id: launchAnimation
            target: lockScreenRoot
            property: "opacity"
            from: 0
            to: 1
            duration: Kirigami.Units.veryLongDuration * 2
        }

        Component.onCompleted: launchAnimation.start();

        Connections {
            target: authenticator
            function onPamTimeoutChanged(): void {
                if (!authenticator.pamTimeout && lockScreenUi.pendingPassword.length > 0) {
                    authenticator.respond(lockScreenUi.pendingPassword);
                    lockScreenUi.pendingPassword = "";
                    mainBlock.enabled = true;
                }
            }
        }

        // ── Background: the desktop wallpaper, blurred and dimmed while the prompt is up ──
        LockBackground {
            id: background
            anchors.fill: parent
            data_: lockScreenUi.d
            fallback: wallpaper            // the plugin wallpaper from System Settings
            focused: lockScreenRoot.uiVisible
            dozing: lockScreenRoot.dozing
        }

        // ── Clock ──
        Item {
            id: clockBox
            property date now: new Date()
            Timer { interval: 1000; running: true; repeat: true; onTriggered: clockBox.now = new Date() }

            anchors.horizontalCenter: parent.horizontalCenter
            width: clockCol.implicitWidth
            height: clockCol.implicitHeight
            // Centre of the screen when idle; moves up to make room for the prompt.
            y: lockScreenRoot.uiVisible ? parent.height * 0.16 : (parent.height - height) / 2 - parent.height * 0.04
            scale: lockScreenRoot.uiVisible ? 0.62 : 1
            Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            transform: Translate { x: lockScreenRoot.dx; y: lockScreenRoot.dy }
            opacity: lockScreenRoot.dozing ? 0.4 : 1
            Behavior on opacity { NumberAnimation { duration: 2000; easing.type: Easing.InOutQuad } }

            layer.enabled: !lockScreenUi.softwareRendering
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#000000"
                shadowOpacity: 0.8
                shadowBlur: 1.0
                blurMax: 40
                shadowScale: 1.02
                shadowVerticalOffset: 2
                shadowHorizontalOffset: 0
            }

            Column {
                id: clockCol
                spacing: -8
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Text {
                        text: lockScreenUi.use24h ? Qt.formatTime(clockBox.now, "HH:mm") : Qt.formatTime(clockBox.now, "h:mm AP").split(" ")[0]
                        color: lockScreenUi.cText
                        font.family: lockScreenUi.fontName
                        font.pixelSize: Math.round(lockScreenRoot.height * 0.15)
                        font.weight: Font.Bold
                    }
                    Text {
                        visible: !lockScreenUi.use24h
                        anchors.baseline: parent.children[0].baseline
                        text: Qt.formatTime(clockBox.now, "AP").toLowerCase()
                        color: lockScreenUi.cAccent
                        font.family: lockScreenUi.fontName
                        font.pixelSize: Math.round(lockScreenRoot.height * 0.04)
                        font.weight: Font.Bold
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clockBox.now, "dddd d MMMM")
                    color: lockScreenUi.cText
                    font.family: lockScreenUi.fontName
                    font.pixelSize: Math.round(lockScreenRoot.height * 0.03)
                    font.weight: Font.Bold
                }
            }
        }

        // ── Prompt (avatar, name, password pill, buttons) ──
        QQC2.StackView {
            id: mainStack
            anchors.fill: parent
            focus: true
            visible: opacity > 0
            opacity: lockScreenRoot.uiVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
            transform: Translate { x: lockScreenRoot.dx; y: lockScreenRoot.dy }

            initialItem: Item {
                id: mainBlock

                // What KDE's logic above expects from its MainBlock.
                readonly property alias mainPasswordBox: passwordBox
                property bool showPassword: false
                property bool passwordInputVisible: true
                signal passwordResult(string password)
                onPasswordResult: password => {
                    if (authenticator.pamTimeout) {
                        lockScreenUi.pendingPassword = password
                        mainBlock.enabled = false
                    } else {
                        authenticator.respond(password)
                    }
                }
                function startLogin() { passwordResult(passwordBox.text); }

                QQC2.StackView.onStatusChanged: {
                    // prepare for presenting again to the user
                    if (QQC2.StackView.status === QQC2.StackView.Activating) {
                        passwordBox.clear();
                        passwordBox.focus = true;
                        root.notification = "";
                    }
                }

                readonly property string notificationMessage: {
                    const parts = [];
                    if (capsLockState.locked) {
                        parts.push(i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Caps Lock is on"));
                    }
                    if (accessibilityStatus.slowKeysEnabled) {
                        parts.push(i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Slow Keys are enabled"));
                    }
                    if (root.notification) {
                        parts.push(root.notification);
                    }
                    return parts.join(" • ");
                }

                Column {
                    id: prompt
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round(lockScreenRoot.height * 0.38)
                    width: 380
                    spacing: 14

                    // Avatar with an accent ring.
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 104; height: 104
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: lockScreenUi.cAccentAlt }
                                GradientStop { position: 1; color: lockScreenUi.cAccent }
                            }
                        }
                        Rectangle {
                            id: faceBg
                            anchors.centerIn: parent
                            width: 96; height: 96; radius: 48
                            color: lockScreenUi.cPanel
                            Text {
                                anchors.centerIn: parent
                                visible: face.status !== Image.Ready
                                text: lockScreenUi.glyph(0xF0004)   // account
                                color: lockScreenUi.cAccent
                                font.family: lockScreenUi.fontName
                                font.pixelSize: 54
                            }
                        }
                        Image {
                            id: face
                            anchors.fill: faceBg
                            source: users.count ? users.get(0).icon : ""
                            sourceSize: Qt.size(192, 192)
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }
                        MultiEffect {
                            anchors.fill: faceBg
                            source: face
                            visible: face.status === Image.Ready
                            maskEnabled: true
                            maskSource: faceMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }
                        Item {
                            id: faceMask
                            anchors.fill: faceBg
                            visible: false
                            layer.enabled: true
                            Rectangle { anchors.fill: parent; radius: width / 2; color: "black" }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: kscreenlocker_userName
                        color: lockScreenUi.cText
                        font.family: lockScreenUi.fontName
                        font.pixelSize: 22
                        font.weight: Font.Bold
                    }

                    // Password pill.
                    Rectangle {
                        id: passwordPill
                        visible: mainBlock.passwordInputVisible
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        height: 50
                        radius: height / 2
                        color: Qt.alpha(lockScreenUi.cPanel, 0.78)
                        border.width: passwordBox.activeFocus ? 2 : 1
                        border.color: passwordBox.activeFocus ? lockScreenUi.cAccent : lockScreenUi.cBorder
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        Text {
                            id: lockGlyph
                            anchors.left: parent.left
                            anchors.leftMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            text: lockScreenUi.glyph(0xF033E)   // lock
                            color: lockScreenUi.cDim
                            font.family: lockScreenUi.fontName
                            font.pixelSize: 18
                        }

                        QQC2.TextField {
                            id: passwordBox
                            anchors.left: lockGlyph.right
                            anchors.leftMargin: 8
                            anchors.right: goButton.left
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            focus: true
                            echoMode: mainBlock.showPassword ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            text: PasswordSync.password
                            placeholderText: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:placeholder in text field", "Password")
                            placeholderTextColor: lockScreenUi.cDim
                            color: lockScreenUi.cText
                            selectionColor: lockScreenUi.cAccent
                            selectedTextColor: lockScreenUi.cAccentText
                            font.family: lockScreenUi.fontName
                            font.pixelSize: 16
                            font.letterSpacing: echoMode === TextInput.Password && text.length ? 3 : 0
                            cursorVisible: visible
                            background: Item {}
                            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText

                            onAccepted: {
                                if (lockScreenRoot.uiVisible) {
                                    mainBlock.startLogin();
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
                                    rejectPasswordAnimation.start();
                                }
                            }
                        }
                        Binding {
                            target: PasswordSync
                            property: "password"
                            value: passwordBox.text
                        }

                        // Round go button inside the pill.
                        Rectangle {
                            id: goButton
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38; height: 38; radius: 19
                            color: goMouse.containsMouse || passwordBox.text.length ? lockScreenUi.cAccent : Qt.alpha(lockScreenUi.cAccent, 0.25)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Text {
                                anchors.centerIn: parent
                                text: lockScreenUi.glyph(0xF0054)   // arrow-right
                                color: passwordBox.text.length || goMouse.containsMouse ? lockScreenUi.cAccentText : lockScreenUi.cText
                                font.family: lockScreenUi.fontName
                                font.pixelSize: 20
                            }
                            MouseArea {
                                id: goMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mainBlock.startLogin()
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button accessible only", "Unlock")
                        }
                    }

                    // Caps lock / "Unlocking failed" / PAM messages, in a small dark pill so they read on any wallpaper.
                    Item {
                        width: parent.width
                        height: 30
                        Rectangle {
                            anchors.centerIn: parent
                            visible: msg.text.length > 0
                            width: Math.min(msg.implicitWidth + 28, parent.width)
                            height: msg.implicitHeight + 10
                            radius: height / 2
                            color: Qt.alpha(lockScreenUi.cPanel, 0.82)
                            border.width: 1
                            border.color: Qt.alpha(lockScreenUi.cAccent, 0.5)
                            Text {
                                id: msg
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.parent.width - 28)
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: mainBlock.notificationMessage
                                color: lockScreenUi.cAccent
                                font.family: lockScreenUi.fontName
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    // Fingerprint / smartcard / password switch, only if there's more than one.
                    RowLayout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: authenticationTypeRepeater.count > 1

                        Repeater {
                            id: authenticationTypeRepeater
                            model: ScreenLocker.AuthenticatorModel

                            delegate: PlasmaComponents3.Button {
                                required property int type
                                required property string iconName
                                required property bool passwordField
                                required property bool expectingPrompt
                                required property string tooltip
                                required property bool showPrompt
                                required property bool functional

                                onFunctionalChanged: {
                                    if (functional) {
                                        return
                                    }
                                    root.notification = ""
                                    mainBlock.passwordInputVisible = false
                                    lockScreenUi.handleMessage(KI18n.i18ndc(
                                        "plasma_shell_org.kde.plasma.desktop",
                                        "@info:status",
                                        "This authentication method is not functioning correctly. Please try another method, and check your system configuration."))
                                }

                                enabled: functional
                                icon.name: iconName
                                icon.color: functional ? undefined : Kirigami.Theme.negativeTextColor
                                checked: authenticator.authenticator === type
                                onClicked: {
                                    authenticator.authenticator = type
                                    root.notification = ""
                                    mainBlock.passwordInputVisible = passwordField
                                    lockScreenUi.expectingPrompt = expectingPrompt
                                    lockScreenUi.showPrompt = showPrompt
                                }

                                PlasmaComponents3.ToolTip.text: tooltip
                                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                                PlasmaComponents3.ToolTip.visible: hovered

                                Component.onCompleted: {
                                    if (checked) {
                                        clicked()
                                    }
                                }
                            }
                        }
                    }

                    // Sleep / hibernate / switch user.
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18
                        RoundButton {
                            glyphCode: 0xF04B2   // sleep
                            label: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button", "Slee&p").replace("&", "")
                            visible: sessionManagement.canSuspend
                            onClicked: sessionManagement.suspend()
                        }
                        RoundButton {
                            glyphCode: 0xF0717   // snowflake: hibernate
                            label: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button", "&Hibernate").replace("&", "")
                            visible: sessionManagement.canHibernate
                            onClicked: sessionManagement.hibernate()
                        }
                        RoundButton {
                            glyphCode: 0xF0019   // account-switch
                            label: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button", "Switch &User").replace("&", "")
                            visible: sessionManagement.canSwitchUser
                            onClicked: sessionManagement.switchUser()
                        }
                    }
                }
            }
        }

        // ── Weather + music pills, bottom centre ──
        Row {
            id: pills
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(parent.height * 0.05)
            spacing: 14
            z: 1
            transform: Translate { x: lockScreenRoot.dx; y: lockScreenRoot.dy }
            opacity: lockScreenRoot.dozing ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 2000; easing.type: Easing.InOutQuad } }

            WeatherPill {
                data_: lockScreenUi.d
                textColor: lockScreenUi.cText
                dimColor: lockScreenUi.cDim
                accent: lockScreenUi.cAccent
                panel: lockScreenUi.cPanel
                border_: lockScreenUi.cBorder
                fontName: lockScreenUi.fontName
            }
            MediaPill {
                textColor: lockScreenUi.cText
                dimColor: lockScreenUi.cDim
                accent: lockScreenUi.cAccent
                accentText: lockScreenUi.cAccentText
                panel: lockScreenUi.cPanel
                border_: lockScreenUi.cBorder
                fontName: lockScreenUi.fontName
                onUsed: fadeoutTimer.restart()
            }
        }

        // ── Synced lyrics above the pills (stay, dimmer, while dozing) ──
        LockLyrics {
            id: lyrics
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: pills.top
            anchors.bottomMargin: 28
            z: 1
            transform: Translate { x: lockScreenRoot.dx; y: lockScreenRoot.dy }
            dozing: lockScreenRoot.dozing
            textColor: lockScreenUi.cText
            dimColor: lockScreenUi.cDim
            accent: lockScreenUi.cAccent
            fontName: lockScreenUi.fontName
        }

        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: lyrics.visible ? lyrics.top : pills.top
                bottomMargin: Kirigami.Units.gridUnit
            }
        }

        // Keyboard layout (only with more than one) and battery, bottom right.
        RowLayout {
            anchors {
                bottom: parent.bottom
                right: parent.right
                margins: Kirigami.Units.smallSpacing
            }
            spacing: Kirigami.Units.smallSpacing
            opacity: lockScreenRoot.uiVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            transform: Translate { x: -Math.abs(lockScreenRoot.dx); y: -Math.abs(lockScreenRoot.dy) }   // corner: only drift inwards

            PlasmaComponents3.ToolButton {
                id: keyboardButton
                focusPolicy: Qt.TabFocus
                Accessible.description: i18ndc("plasma_shell_org.kde.plasma.desktop", "Button to change keyboard layout", "Switch layout")
                icon.name: "input-keyboard"
                PW.KeyboardLayoutSwitcher {
                    id: keyboardLayoutSwitcher
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                }
                text: keyboardLayoutSwitcher.layoutNames.longName
                onClicked: keyboardLayoutSwitcher.keyboardLayout.switchToNextLayout()
                visible: keyboardLayoutSwitcher.hasMultipleKeyboardLayouts
            }
            Battery {}
        }
    }

    // Small round icon button with its name underneath.
    component RoundButton: Column {
        id: rb
        property int glyphCode
        property string label
        signal clicked()
        spacing: 6
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 48; height: 48; radius: 24
            color: rbMouse.containsMouse ? Qt.alpha(lockScreenUi.cAccent, 0.3) : Qt.alpha(lockScreenUi.cPanel, 0.7)
            border.width: 1
            border.color: rbMouse.containsMouse ? lockScreenUi.cAccent : lockScreenUi.cBorder
            Behavior on color { ColorAnimation { duration: 150 } }
            Text {
                anchors.centerIn: parent
                text: lockScreenUi.glyph(rb.glyphCode)
                color: rbMouse.containsMouse ? lockScreenUi.cAccent : lockScreenUi.cText
                font.family: lockScreenUi.fontName
                font.pixelSize: 21
            }
            MouseArea {
                id: rbMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rb.clicked()
            }
            Accessible.role: Accessible.Button
            Accessible.name: rb.label
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: rb.label
            color: Qt.alpha(lockScreenUi.cText, 0.85)
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.25)
            font.family: lockScreenUi.fontName
            font.pixelSize: 12
        }
    }
}
