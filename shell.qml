// Dark Souls III title-screen greeter for greetd. Runs as: cage -s -- quickshell -p shell.qml
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property var users: []
    property var sessions: [] // {name, exec, id, desktop}
    property int userIdx: 0
    property int sessIdx: 0
    property string pw: ""
    property int sel: 1 // 0 user, 1 password, 2 session, 3 quit
    property string status: ""

    readonly property string user: users[userIdx] ?? ""
    readonly property var session: sessions[sessIdx]
    readonly property bool busy: Greetd.state !== GreetdState.Inactive

    function login() {
        // No empty password: Enter that dismisses YOU DIED would cost a pam_faillock attempt (3 lock you out).
        if (busy || !user || !session || !pw) return;
        status = "";
        Greetd.createSession(user);
    }

    function launch() {
        const env = ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=" + session.id];
        if (session.desktop) env.push("XDG_CURRENT_DESKTOP=" + session.desktop);
        // greetd joins cmd with spaces and runs it via sh -c, so the Exec line goes in as one string.
        Greetd.launch([session.exec], env);
    }

    function cycle(d) {
        if (sel === 0 && users.length) userIdx = (userIdx + d + users.length) % users.length;
        if (sel === 2 && sessions.length) sessIdx = (sessIdx + d + sessions.length) % sessions.length;
    }

    function key(e) {
        e.accepted = true;
        if (busy) return;
        if (banner.visible) { anim.stop(); banner.opacity = 0; } // any key skips YOU DIED
        switch (e.key) {
        case Qt.Key_Up: case Qt.Key_Backtab: sel = (sel + 3) % 4; break;
        case Qt.Key_Down: case Qt.Key_Tab: sel = (sel + 1) % 4; break;
        case Qt.Key_Left: cycle(-1); break;
        case Qt.Key_Right: cycle(1); break;
        case Qt.Key_Escape: pw = ""; break;
        case Qt.Key_Backspace: pw = pw.slice(0, -1); break;
        case Qt.Key_Return: case Qt.Key_Enter:
            // try.sh sets DS_GREETER_TRY: there Quit must not power off the dev machine.
            if (sel === 3) Quickshell.execDetached(Quickshell.env("DS_GREETER_TRY") ? ["echo", "would power off"] : ["systemctl", "poweroff"]);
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
            root.status = error; // Quickshell ends the session itself after an error
            anim.stop(); // a failed launch must not leave the screen faded to black
            scene.opacity = 1;
            banner.opacity = 0;
        }
        function onReadyToLaunch() { saveLast.running = true; banner.show(true); }
    }

    // Users, sessions and the last choice, in one cheap call.
    Process {
        running: true
        command: ["sh", "-c", `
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
                    if (f[0] === "U") u.push(f[1]);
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

    FontLoader { id: garamond; source: "fonts/EBGaramond-Regular.otf" }
    FontLoader { source: "fonts/EBGaramond-Bold.otf" }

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

            // Logo: Garamond Bold caps on a hairline, worn by black specks (invisible on the black screen).
            Item {
                id: logo
                readonly property real px: Math.min(win.width * 0.105, win.height * 0.2)
                readonly property real midline: dark.baselineOffset - px * 0.33 // middle of the capitals
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.42 - midline
                width: parent.width * 0.92
                height: word.height
                opacity: menuCol.opacity // the banners show on a clear screen

                Rectangle {
                    y: logo.midline
                    width: parent.width
                    height: Math.max(1, win.height * 0.0015)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.1; color: "#e8e8e8" }
                        GradientStop { position: 0.9; color: "#e8e8e8" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
                Row {
                    id: word
                    anchors.horizontalCenter: parent.horizontalCenter
                    transform: Scale { origin.y: logo.midline; yScale: 1.2 } // DS3 capitals are taller than Garamond's
                    Text {
                        id: dark
                        text: "DARK"
                        color: "#f4f4f4"
                        font.family: garamond.font.family
                        font.bold: true
                        font.pixelSize: logo.px
                        font.letterSpacing: logo.px * 0.03
                    }
                    Item { id: gap; width: logo.px * 0.32; height: 1 }
                    Text {
                        text: "SOULS"
                        color: "#f4f4f4"
                        font.family: garamond.font.family
                        font.bold: true
                        font.pixelSize: logo.px
                        font.letterSpacing: logo.px * 0.03
                    }
                    Text {
                        leftPadding: logo.px * 0.15
                        text: "III"
                        color: "#f4f4f4"
                        font.family: garamond.font.family
                        font.bold: true
                        font.pixelSize: logo.px
                        font.letterSpacing: -logo.px * 0.03 // serifs touch, like the block numeral
                    }
                }
                Rectangle { // the ring between the words, outside the Row so the stretch keeps it round
                    x: word.x + gap.x + gap.width / 2 - width / 2
                    y: logo.midline - height / 2 + logo.px * 0.06
                    width: logo.px * 0.56
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.color: "#f4f4f4"
                    border.width: Math.max(1, logo.px * 0.025)
                }
                Image { anchors.fill: parent; source: "img/wear.png" }
            }

            Column {
                id: menuCol
                readonly property real rowH: win.height * 0.0425
                anchors.horizontalCenter: parent.horizontalCenter
                width: win.width * 0.3
                y: logo.y + logo.midline + logo.px * 0.72 - rowH * 0.75 // chevron sits just under the logo
                opacity: banner.visible ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 300 } }

                Item {
                    width: parent.width
                    height: menuCol.rowH * 1.5
                    Image {
                        anchors.centerIn: parent
                        source: "img/chevron.png"
                        width: win.height * 0.02
                        height: width / 2
                    }
                }

                Repeater {
                    model: 4
                    Item {
                        id: row
                        required property int index
                        readonly property bool on: root.sel === index
                        width: parent.width
                        height: menuCol.rowH

                        Image { // gold glow under the selected item
                            anchors.centerIn: parent
                            source: "img/glow.png"
                            width: win.width * 0.19
                            height: parent.height * 1.1
                            opacity: row.on ? 0.8 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.label(row.index, row.on)
                            // ends of the list and the empty password are dimmed, as in the game
                            color: row.on ? "#f2ead4"
                                 : row.index === 0 || row.index === 3 || (row.index === 1 && !root.pw) ? "#8c8c8c" : "#e2e2e2"
                            font.family: garamond.font.family
                            font.pixelSize: win.height * 0.022
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { root.sel = row.index; root.cycle(1); }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: menuCol.rowH * 1.5
                    Image {
                        anchors.centerIn: parent
                        source: "img/chevron.png"
                        mirrorVertically: true
                        width: win.height * 0.02
                        height: width / 2
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.status
                    color: "#8c8c8c"
                    font.family: garamond.font.family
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
                    font.family: garamond.font.family
                    font.pixelSize: parent.height * 0.11
                    font.letterSpacing: parent.height * 0.006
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
