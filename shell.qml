// Dark Souls themed greeter for greetd. Runs as: cage -s -- quickshell -p shell.qml
import QtQuick
import QtQuick.Effects
import QtQuick.Particles
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property string host: ""
    property var users: []
    property var sessions: [] // {name, exec, id, desktop}
    property int userIdx: 0
    property int sessIdx: 0
    property string pw: ""
    property bool menu: false
    property int sel: 1 // 0 user, 1 password, 2 session, 3 quit
    property string status: ""

    readonly property string user: users[userIdx] ?? ""
    readonly property var session: sessions[sessIdx]
    readonly property bool busy: Greetd.state !== GreetdState.Inactive

    function login() {
        if (busy || !user || !session) return;
        status = "";
        Greetd.createSession(user);
    }

    function launch() {
        const env = ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=" + session.id];
        if (session.desktop) env.push("XDG_CURRENT_DESKTOP=" + session.desktop);
        Greetd.launch(["sh", "-c", "exec " + session.exec], env);
    }

    function cycle(d) {
        if (sel === 0 && users.length) userIdx = (userIdx + d + users.length) % users.length;
        if (sel === 2 && sessions.length) sessIdx = (sessIdx + d + sessions.length) % sessions.length;
    }

    function key(e) {
        e.accepted = true;
        if (busy) return;
        if (banner.visible) { anim.stop(); banner.opacity = 0; } // any key skips YOU DIED
        const wake = !menu;
        menu = true;
        switch (e.key) {
        case Qt.Key_Up: case Qt.Key_Backtab: sel = (sel + 3) % 4; break;
        case Qt.Key_Down: case Qt.Key_Tab: sel = (sel + 1) % 4; break;
        case Qt.Key_Left: cycle(-1); break;
        case Qt.Key_Right: cycle(1); break;
        case Qt.Key_Escape: pw = ""; break;
        case Qt.Key_Backspace: pw = pw.slice(0, -1); break;
        case Qt.Key_Return: case Qt.Key_Enter:
            if (wake) break;
            if (sel === 3) Quickshell.execDetached(["systemctl", "poweroff"]);
            else login();
            break;
        default:
            // shortcut: raw key text, no input method/compose; fine for passwords on a plain layout.
            if (/^[^\x00-\x1f\x7f]+$/.test(e.text)) { pw += e.text; sel = 1; }
        }
    }

    function label(i, on) {
        const arrows = s => on ? "‹   " + s + "   ›" : s;
        switch (i) {
        case 0: return users.length > 1 ? arrows(user) : user;
        case 1: return pw ? "•".repeat(Math.min(pw.length, 20)) : "Password";
        case 2: return session ? (sessions.length > 1 ? arrows(session.name) : session.name) : "No sessions";
        case 3: return "Quit Game";
        }
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            // shortcut: every prompt gets the password, so OTP/2FA PAM stacks won't work.
            if (responseRequired) Greetd.respond(root.pw);
            else root.status = message;
        }
        function onAuthFailure(message) { root.pw = ""; banner.show(false); }
        function onError(error) {
            root.status = error;
            Greetd.cancelSession();
            anim.stop(); // a failed launch must not leave the screen faded to black
            scene.opacity = 1;
            banner.opacity = 0;
        }
        function onReadyToLaunch() { saveLast.running = true; banner.show(true); }
    }

    // Users, sessions, hostname and the last choice, in one cheap call.
    Process {
        running: true
        command: ["sh", "-c", `
            printf 'H\\t%s\\n' "$(uname -n)"
            awk -F: '$3>=1000 && $3<60000 && $7 !~ /(nologin|false)$/ {print "U\\t" $1}' /etc/passwd
            for f in /usr/share/wayland-sessions/*.desktop; do
                awk -v id="$(basename "$f" .desktop)" '
                    /^Name=/ && !n {n=substr($0,6)} /^Exec=/ && !e {e=substr($0,6)}
                    /^DesktopNames=/ && !d {d=substr($0,14); gsub(/;/,":",d); sub(/:$/,"",d)}
                    /^(Hidden|NoDisplay)=true/ {h=1}
                    END {if (!h && e) print "S\\t" n "\\t" e "\\t" id "\\t" d}' "$f"
            done
            cat /var/cache/ds-greeter/last 2>/dev/null`]
        stdout: StdioCollector {
            onStreamFinished: {
                const u = [], s = [];
                let last = [];
                for (const line of text.split("\n")) {
                    const f = line.split("\t");
                    if (f[0] === "H") root.host = f[1];
                    else if (f[0] === "U") u.push(f[1]);
                    else if (f[0] === "S") s.push({ name: f[1], exec: f[2], id: f[3], desktop: f[4] });
                    else if (f[0] === "L") last = f;
                }
                root.users = u;
                root.sessions = s;
                root.userIdx = Math.max(0, u.indexOf(last[1]));
                root.sessIdx = Math.max(0, s.findIndex(x => x.id === (last[2] ?? "hyprland")));
            }
        }
    }

    Process {
        id: saveLast
        command: ["sh", "-c", 'printf "L\\t%s\\t%s\\n" "$1" "$2" > /var/cache/ds-greeter/last',
                  "_", root.user, root.session?.id ?? ""]
    }

    FontLoader { id: cinzel; source: "fonts/Cinzel-Regular.ttf" }
    FontLoader { source: "fonts/Cinzel-Bold.ttf" }

    FloatingWindow {
        id: win
        visible: true
        color: "black"
        implicitWidth: 1280 // cage fullscreens it; this only matters in try.sh
        implicitHeight: 720

        Item {
            id: scene
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => root.key(e)
            NumberAnimation on opacity { from: 0; to: 1; duration: 700 }

            MouseArea { anchors.fill: parent; onClicked: root.menu = true }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#000000" }
                    GradientStop { position: 0.6; color: "#050302" }
                    GradientStop { position: 1; color: "#160802" }
                }
            }

            // Bonfire light on the floor.
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * 0.45
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "#3a1405" }
                }
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.6; duration: 170 }
                    NumberAnimation { to: 1; duration: 260 }
                    NumberAnimation { to: 0.8; duration: 140 }
                    NumberAnimation { to: 1; duration: 330 }
                }
            }

            ParticleSystem { id: ps }

            ImageParticle {
                system: ps
                anchors.fill: parent
                groups: ["fire"]
                source: "qrc:///particleresources/glowdot.png"
                color: "#ff4a0c"
                colorVariation: 0.06
                alpha: 0.1
                entryEffect: ImageParticle.Fade
            }
            ImageParticle {
                system: ps
                anchors.fill: parent
                groups: ["ember"]
                source: "qrc:///particleresources/glowdot.png"
                color: "#ffb04a"
                colorVariation: 0.15
                entryEffect: ImageParticle.Fade
            }
            Emitter {
                system: ps
                group: "fire"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width * 0.05
                height: 8
                emitRate: 70
                lifeSpan: 1000
                lifeSpanVariation: 300
                size: parent.height * 0.07
                sizeVariation: size * 0.4
                endSize: size * 0.1
                velocity: AngleDirection {
                    angle: 270
                    angleVariation: 8
                    magnitude: win.height * 0.17
                    magnitudeVariation: win.height * 0.04
                }
            }
            Emitter {
                system: ps
                group: "ember"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width * 0.5
                height: parent.height * 0.1
                emitRate: 12
                lifeSpan: 8000
                lifeSpanVariation: 3000
                size: 5
                sizeVariation: 3
                endSize: 1
                velocity: AngleDirection {
                    angle: 270
                    angleVariation: 20
                    magnitude: win.height * 0.07
                    magnitudeVariation: win.height * 0.04
                }
            }
            Wander { system: ps; groups: ["ember"]; xVariance: 80; pace: 80 }

            Text {
                id: title
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: font.letterSpacing / 2 // letter spacing pads the right edge
                y: parent.height * 0.2
                text: root.host.toUpperCase()
                color: "#e6dfd0"
                font.family: cinzel.font.family
                font.weight: Font.Bold
                font.pixelSize: parent.height * 0.1
                font.letterSpacing: parent.height * 0.015
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#ff6a20"
                    shadowBlur: 1
                    shadowOpacity: 0.4
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: title.bottom
                anchors.topMargin: parent.height * 0.015
                spacing: parent.height * 0.025
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.width * 0.12
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: "#a8875a" }
                    }
                }
                Text {
                    text: "Prepare to Die"
                    color: "#a8875a"
                    font.family: cinzel.font.family
                    font.pixelSize: win.height * 0.022
                    font.letterSpacing: win.height * 0.0066
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.width * 0.12
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#a8875a" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.72
                visible: !root.menu
                text: "Press Any Button"
                color: "#cfc6b4"
                font.family: cinzel.font.family
                font.pixelSize: parent.height * 0.028
                font.letterSpacing: parent.height * 0.0056
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: !root.menu
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.2; duration: 900; easing.type: Easing.InOutSine }
                }
            }

            Column {
                id: menuCol
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.52
                opacity: root.menu && !banner.visible ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 300 } }

                Repeater {
                    model: 4
                    Item {
                        id: row
                        required property int index
                        readonly property bool on: root.sel === index
                        width: win.width * 0.5
                        height: win.height * 0.062

                        Rectangle { // the soft highlight band of the in-game menus
                            anchors.fill: parent
                            opacity: row.on ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 0.5; color: "#30ffe6c0" }
                                GradientStop { position: 1; color: "transparent" }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.label(row.index, row.on)
                            color: row.index === 1 && !root.pw ? "#5e574d" : row.on ? "#f2ead8" : "#8a8276"
                            font.family: cinzel.font.family
                            font.pixelSize: win.height * 0.03
                            font.letterSpacing: 2
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { root.menu = true; root.sel = row.index; root.cycle(1); }
                        }
                    }
                }

                Text {
                    width: win.width * 0.5
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: win.height * 0.02
                    text: root.status
                    color: "#8a8276"
                    font.family: cinzel.font.family
                    font.pixelSize: win.height * 0.02
                }
            }

            // YOU DIED / BONFIRE LIT
            Item {
                id: banner
                property bool lit: false
                anchors.fill: parent
                opacity: 0
                visible: opacity > 0

                function show(ok) { lit = ok; anim.restart(); }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: parent.height * 0.22
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.5; color: "#e0000000" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
                Text {
                    id: bannerText
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: font.letterSpacing / 2
                    text: banner.lit ? "BONFIRE LIT" : "YOU DIED"
                    color: banner.lit ? "#e8b860" : "#a01a12"
                    font.family: cinzel.font.family
                    font.pixelSize: parent.height * 0.1
                    font.letterSpacing: parent.height * 0.008
                    layer.enabled: banner.lit
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: "#ff8a30"
                        shadowBlur: 1
                        shadowOpacity: 0.6
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 0
                    }
                }

                ParallelAnimation {
                    id: anim
                    NumberAnimation {
                        target: bannerText; property: "scale"
                        from: 0.95; to: 1.05; duration: banner.lit ? 1300 : 2600
                    }
                    SequentialAnimation {
                        NumberAnimation { target: banner; property: "opacity"; from: 0; to: 1; duration: 350 }
                        PauseAnimation { duration: banner.lit ? 500 : 1700 }
                        // On success the whole scene fades to black, then the session starts.
                        NumberAnimation { target: banner.lit ? scene : banner; property: "opacity"; to: 0; duration: 450 }
                        ScriptAction { script: if (banner.lit) root.launch() }
                    }
                }
            }
        }
    }
}
