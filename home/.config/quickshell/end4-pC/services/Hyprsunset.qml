pragma Singleton

import QtQuick
import qs
import qs.modules.common
import qs.services
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * Night light (hyprsunset) control.
 *
 * Reworked 2026-11-18 (was slow and flaky to apply):
 * - The schedule is applied as soon as the shell/config loads (it used to skip the first
 *   evaluation and wait for the next minute tick, after load() had forced identity).
 * - hyprsunset is started with the wanted state (-t / -i), never its 6000K default, and
 *   each change runs in one process that retries until hyprsunset answers "ok" (it used
 *   to start hyprsunset and send the command in parallel, which failed silently).
 * - On/off is tracked here: `hyprctl hyprsunset temperature` keeps reporting the set
 *   temperature even while identity is active, so it can't tell whether the filter is on.
 * - The minute tick only re-sends the color matrix when the state changes; otherwise it runs
 *   a read-only liveness check. Unlock, monitor hotplug and config reload re-apply at once.
 * - 2026-12-19: waking from sleep re-applies within ~2 s (wakeWatch), so the lock screen
 *   already shows the right filter instead of switching only after unlock.
 */
Singleton {
    id: root
    signal gammaChangeAttempt()

    readonly property real gammaLowerLimit: 25
    readonly property bool isNiri: WM.compositor === "niri"

    property string from: Config.options?.light?.night?.from ?? "19:00"
    property string to: Config.options?.light?.night?.to ?? "06:30"
    property bool automatic: (Config.options?.light?.night?.automatic ?? false) && (Config?.ready ?? true)
    property int colorTemperature: Config.options?.light?.night?.colorTemperature ?? 5000
    property int gamma: 100
    property bool shouldBeOn
    property bool temperatureActive: false
    property bool loaded: false // Set by load(); nothing is applied before the shell has started

    property int fromHour: Number(from.split(":")[0])
    property int fromMinute: Number(from.split(":")[1])
    property int toHour: Number(to.split(":")[0])
    property int toMinute: Number(to.split(":")[1])

    // [hour, minute] read straight from the "HH:MM" text. onFromChanged/onToChanged can run
    // before the fromHour/... bindings above have updated, so the schedule logic reads the
    // text itself; otherwise a schedule edit only took effect at the next minute tick.
    function hm(text) {
        const parts = String(text).split(":");
        return [Number(parts[0]), Number(parts[1])];
    }

    property int clockHour: DateTime.clock.hours
    property int clockMinute: DateTime.clock.minutes

    // Manual override, like Night Shift on a phone: switching night light on/off by hand
    // while the schedule is on holds until the next scheduled on/off time, then the schedule
    // takes over again. Stored as an absolute time, so midnight and sleep/resume can't
    // confuse it (minute-of-day math did, and could drop the override at the next tick).
    property var manualActive // undefined = following the schedule, else the state chosen by hand
    property real manualUntil: 0 // ms timestamp when the override ends

    // The next schedule boundary (the "from" or "to" time) strictly after `date`
    function nextBoundaryAfter(date) {
        let next = Infinity;
        const times = [root.hm(root.from), root.hm(root.to)];
        for (let day = 0; day <= 1; day++) {
            for (let i = 0; i < times.length; i++) {
                const d = new Date(date.getTime());
                d.setDate(d.getDate() + day);
                d.setHours(times[i][0], times[i][1], 0, 0);
                if (d.getTime() > date.getTime() && d.getTime() < next)
                    next = d.getTime();
            }
        }
        return next;
    }

    onClockMinuteChanged: reEvaluate()
    onFromChanged: { if (root.manualActive !== undefined) root.manualUntil = root.nextBoundaryAfter(new Date()); reEvaluate(); }
    onToChanged: { if (root.manualActive !== undefined) root.manualUntil = root.nextBoundaryAfter(new Date()); reEvaluate(); }
    onAutomaticChanged: {
        root.manualActive = undefined;
        reEvaluate(true);
    }

    // Is minute-of-day t inside the night window [from, to)? The end is exclusive: at "to"
    // night light is already off. (It used to count "to" as night, so it went off a minute
    // late, and a manual override ending at "to" flashed it on for that minute.)
    function inBetween(t, from, to) {
        if (from < to) {
            return (t >= from && t < to);
        } else {
            return (t >= from || t < to);
        }
    }

    // force: re-send the state even if it should already be applied
    function reEvaluate(force = false) {
        // Read the time directly: right after resume the SystemClock can still hold the old minute
        const now = new Date();
        const t = now.getHours() * 60 + now.getMinutes();
        const fromHm = root.hm(root.from);
        const toHm = root.hm(root.to);
        const from = fromHm[0] * 60 + fromHm[1];
        const to = toHm[0] * 60 + toHm[1];

        if (root.manualActive !== undefined && now.getTime() >= root.manualUntil) {
            root.manualActive = undefined; // a scheduled on/off time has passed: back to the schedule
        }
        root.shouldBeOn = inBetween(t, from, to);
        root.ensureState(force);
    }

    function ensureState(force = false) {
        if (!root.loaded || !root.automatic || root.manualActive !== undefined)
            return;
        if (force || root.shouldBeOn !== root.temperatureActive) {
            if (root.shouldBeOn)
                root.enableTemperature();
            else
                root.disableTemperature();
        } else {
            root.verify();
        }
    }

    // Re-send the current state, e.g. after unlock, monitor hotplug or a Hyprland config reload
    function reapply() {
        if (!root.loaded || root.isNiri)
            return;
        if (root.manualActive !== undefined && Date.now() >= root.manualUntil)
            root.manualActive = undefined; // the override ran out (e.g. while asleep)
        if (root.manualActive !== undefined) {
            if (root.manualActive) root.enableTemperature();
            else root.disableTemperature();
        } else if (root.automatic) {
            root.reEvaluate(true);
        } else if (root.temperatureActive) {
            root.enableTemperature();
        }
    }

    function startHyprsunset() {
        if (root.isNiri) return;
        Quickshell.execDetached(["bash", "-c", "pidof hyprsunset >/dev/null || exec setsid -f hyprsunset \"$@\"", "bash",
            ...(root.temperatureActive ? ["-t", `${root.colorTemperature}`] : ["-i"])]);
    }

    function load() {
        if (root.isNiri) {
            root.disableTemperature();
            return;
        }
        root.loaded = true;
        if (root.automatic)
            root.reEvaluate(true); // Apply the schedule right away instead of at the next minute
        else if (Config?.ready ?? true)
            root.disableTemperature(); // Manual mode starts off, as before
        // If the config isn't loaded yet, onAutomaticChanged applies it once it is
    }

    function enableTemperature() {
        if (root.isNiri) {
            root.startNiriSunset(root.colorTemperature);
        } else {
            applyProc.want = "on";
            applyProc.temperature = root.colorTemperature;
            applyProc.running = false;
            applyProc.running = true;
        }
        root.temperatureActive = true;
    }

    function disableTemperature() {
        if (root.isNiri) {
            root.stopNiriSunset();
        } else {
            applyProc.want = "off";
            applyProc.running = false;
            applyProc.running = true;
        }
        root.temperatureActive = false;
    }

    // Starts hyprsunset in the wanted state if needed, then retries until it answers "ok"
    Process {
        id: applyProc
        property string want: "off"
        property int temperature: 5000
        command: ["bash", "-c", `
            want=$1; temp=$2
            if ! pidof hyprsunset >/dev/null; then
                [ "$want" = off ] && exit 0 # not running = no filter
                setsid -f hyprsunset -t "$temp" >/dev/null 2>&1
            fi
            for i in $(seq 1 50); do
                if [ "$want" = on ]; then r=$(hyprctl hyprsunset temperature "$temp" 2>/dev/null)
                else r=$(hyprctl hyprsunset identity 2>/dev/null); fi
                [ "$r" = ok ] && exit 0
                sleep 0.1
            done
            exit 1`, "bash", want, `${temperature}`]
        onExited: (exitCode, exitStatus) => {
            // exitStatus 0 = normal exit; a restart kills the old run (crash exit), which is not a failure
            if (exitCode !== 0 && exitStatus == 0) {
                console.warn(`[Hyprsunset] hyprsunset did not accept "${want}" within 5s`);
                if (want === "on") root.temperatureActive = false;
            }
        }
    }

    // Read-only check that the filter is still in place (no color matrix rewrite)
    function verify() {
        if (root.isNiri || !root.temperatureActive || applyProc.running)
            return;
        verifyProc.running = true;
    }

    Process {
        id: verifyProc
        command: ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            id: verifyCollector
            onStreamFinished: {
                if (root.temperatureActive && verifyCollector.text.trim() !== `${root.colorTemperature}`)
                    root.enableTemperature(); // hyprsunset died or lost its temperature
            }
        }
    }

    function setGamma(gamma) {
        root.gamma = Math.max(root.gammaLowerLimit, Math.min(100, gamma));
        root.gammaChangeAttempt();

        if (root.isNiri) {
            return;
        }
        gammaProc.startArgs = root.temperatureActive ? ["-t", `${root.colorTemperature}`] : ["-i"];
        gammaProc.running = false;
        gammaProc.running = true;
    }

    Process {
        id: gammaProc
        property var startArgs: ["-i"]
        command: ["bash", "-c", `
            gamma=$1; shift
            pidof hyprsunset >/dev/null || setsid -f hyprsunset "$@" >/dev/null 2>&1
            for i in $(seq 1 50); do
                [ "$(hyprctl hyprsunset gamma "$gamma" 2>/dev/null)" = ok ] && exit 0
                sleep 0.1
            done
            exit 1`, "bash", `${root.gamma}`, ...startArgs]
    }

    function startNiriSunset(temp) {
        const low = temp;
        const high = temp + 50;
        Quickshell.execDetached(["bash", "-c",
            `pkill -x wlsunset; sleep 0.05; wlsunset -T ${high} -t ${low} -S 23:59 -s 00:00 -d 1 & disown`]);
    }

    function stopNiriSunset() {
        Quickshell.execDetached(["bash", "-c", "pkill -x wlsunset"]);
    }

    // The on/off state is tracked here (hyprsunset can't report identity); this only
    // notices a hyprsunset that is no longer running.
    function fetchState() {
        if (root.isNiri) {
            niriFetchProc.running = true;
        } else {
            fetchProc.running = true;
        }
    }

    Process {
        id: fetchProc
        running: false
        command: ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            id: stateCollector
            onStreamFinished: {
                if (!/^\d+$/.test(stateCollector.text.trim()))
                    root.temperatureActive = false;
            }
        }
    }

    Process {
        id: niriFetchProc
        running: false
        command: ["bash", "-c", "pgrep -x wlsunset"]
        stdout: StdioCollector {
            id: niriStateCollector
            onStreamFinished: {
                root.temperatureActive = niriStateCollector.text.trim().length > 0;
            }
        }
    }

    function toggleTemperature(active = undefined) {
        const current = root.manualActive !== undefined ? root.manualActive : root.temperatureActive;
        root.manualActive = active !== undefined ? active : !current;
        root.manualUntil = root.nextBoundaryAfter(new Date());
        if (root.manualActive) {
            root.enableTemperature();
        } else {
            root.disableTemperature();
        }
    }

    // Re-apply right away when the filter could have been lost or the time jumped (resume)
    Connections {
        target: GlobalStates
        function onScreenLockedChanged() {
            if (!GlobalStates.screenLocked) reapplyTimer.restart();
        }
    }

    Connections {
        target: Hyprland
        enabled: !root.isNiri
        function onRawEvent(event) {
            if (event.name.startsWith("monitoradded") || event.name === "configreloaded")
                reapplyTimer.restart();
        }
    }

    Timer {
        id: reapplyTimer
        interval: 400
        onTriggered: root.reapply()
    }

    // Waking from sleep. Timers don't count the time asleep, so the schedule used to be
    // re-checked only at the next minute change (or unlock): the lock screen kept the old
    // filter, and waking at the same minute it went to sleep (02:32 -> 16:32) made it wait a
    // whole extra minute. Notice the clock jumping instead and re-apply within ~2 s of waking.
    Timer {
        id: wakeWatch
        interval: 2000
        running: true
        repeat: true
        property real last: Date.now()
        onTriggered: {
            const now = Date.now();
            if (now - last > interval + 30000) reapplyTimer.restart();
            last = now;
        }
    }

    Connections {
        target: Config.options.light.night
        function onColorTemperatureChanged() {
            if (!root.temperatureActive) return;
            root.enableTemperature();
        }
    }
}
