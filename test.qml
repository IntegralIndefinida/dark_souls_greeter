// Run by test.sh: types a wrong password into the real shell.qml, then the right one. Not in dev/: Quickshell only loads files below its start folder.
import QtQuick
import Quickshell

ShellRoot {
    id: test
    property int step: 0

    function enter(pw) {
        for (const c of pw) greeter.item.key({ key: 0, text: c });
        greeter.item.key({ key: Qt.Key_Return, text: "" });
    }

    LazyLoader { id: greeter; source: "shell.qml"; loading: true }

    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            const g = greeter.item;
            if (!g || !g.sessions.length || g.busy) return;
            if (test.step === 0) {
                for (const s of g.sessions) console.log("SESSION", s.exec);
                test.step = 1;
                test.enter("nope");
            } else if (test.step === 1 && g.pw === "") { // a failed login must clear the password
                test.step = 2;
                test.enter("password"); // Quickshell quits by itself once the session starts
            }
        }
    }
}
