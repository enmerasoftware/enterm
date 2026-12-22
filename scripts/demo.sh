#!/bin/zsh
# Records the 30-second race demo: Claude Code, Codex and Gemini on one task in a small web project, the results
# page with tests, then the share card. Uses the real programs and your own logins; nothing in your Enterm setup
# changes (the app runs on a throwaway Enterm folder). Needs ffmpeg.
#
#   scripts/demo.sh            real agents, writes build/demo/enterm-race.mp4
#   scripts/demo.sh --dry      fake agents, to try the pipeline without spending anything
#
# Also leaves build/demo/stills/results.png and timeline.png; a still of the race itself is any frame in frames/.
# An agent that asks you something (trusting the folder, a command outside its sandbox) waits for your answer.
set -e
root=${0:A:h:h}
work=$root/build/demo
dry=0; [[ "$1" == "--dry" ]] && dry=1
programs=${DEMO_PROGRAMS:-claude,codex,gemini}
task=${DEMO_TASK:-"Add a dark mode toggle to the settings page. Remember the choice in localStorage and add a test for it."}
command -v ffmpeg >/dev/null || { echo "ffmpeg is needed: brew install ffmpeg"; exit 1; }

rm -rf $work && mkdir -p $work/bin $work/frames $work/dbg

# The project the agents race on.
app=$work/notes-app
mkdir -p $app/test
cat > $app/package.json <<'EOF'
{ "name": "notes-app", "version": "1.0.0", "type": "module", "scripts": { "test": "node --test" } }
EOF
cat > $app/settings.js <<'EOF'
// Settings for the notes app. Each setting reads and writes localStorage through the store passed in.
export function createSettings(store) {
  return {
    fontSize: () => Number(store.getItem('fontSize') || 14),
    setFontSize: (size) => store.setItem('fontSize', String(size)),
  };
}
EOF
cat > $app/settings.html <<'EOF'
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>Settings</title><link rel="stylesheet" href="style.css"></head>
<body>
  <h1>Settings</h1>
  <label>Font size <input id="font" type="number" min="10" max="24"></label>
  <script type="module" src="settings-page.js"></script>
</body>
</html>
EOF
cat > $app/settings-page.js <<'EOF'
import { createSettings } from './settings.js';
const settings = createSettings(localStorage);
const font = document.getElementById('font');
font.value = settings.fontSize();
font.addEventListener('change', () => settings.setFontSize(font.value));
EOF
cat > $app/style.css <<'EOF'
body { font: 16px/1.5 system-ui, sans-serif; margin: 40px; background: #fff; color: #111; }
EOF
cat > $app/test/settings.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert';
import { createSettings } from '../settings.js';

const memory = () => { const m = new Map(); return { getItem: (k) => m.get(k) ?? null, setItem: (k, v) => m.set(k, v) }; };

test('font size defaults to 14 and is remembered', () => {
  const store = memory();
  assert.equal(createSettings(store).fontSize(), 14);
  createSettings(store).setFontSize(18);
  assert.equal(createSettings(store).fontSize(), 18);
});
EOF
(cd $app && git init -q && git add . && git -c user.name=demo -c user.email=demo@example.com commit -qm "Notes app")

if (( dry )); then
  # Stand-ins that change a file, talk for a while and report the end of their turn the way each real one does.
  for name in claude codex gemini; do
    cat > $work/bin/$name <<EOF
#!/usr/bin/env python3
import sys, time, json, os, subprocess, random
name = "$name"
work = {"claude": 9, "codex": 13, "gemini": 17}[name]
cli = os.environ.get("ENTERM_CLI", "enterm")
if name == "claude": subprocess.run([cli, "event", "working"])
for n in range(work * 2):
    print(f"\x1b[2m{name}\x1b[0m editing settings.js ({n})", flush=True); time.sleep(0.5)
open("settings.js", "a").write("\nexport const theme = (store) => store.getItem('theme') || 'light';\n")
if name == "codex":
    args = sys.argv[1:]
    for i, a in enumerate(args):
        if a == "-c" and args[i+1].startswith("notify="):
            subprocess.run(json.loads(args[i+1][7:]) + [json.dumps({"type": "agent-turn-complete", "last-assistant-message": "Done"})])
elif name == "gemini" and os.environ.get("GEMINI_CLI_SYSTEM_SETTINGS_PATH"):
    s = json.load(open(os.environ["GEMINI_CLI_SYSTEM_SETTINGS_PATH"]))
    for e in s["hooks"]["AfterAgent"]:
        for h in e["hooks"]: subprocess.run(h["command"], shell=True, input=b'{"hook_event_name":"AfterAgent"}')
else:
    subprocess.run([cli, "event", "stop"])
sys.stdin.read()
EOF
    chmod +x $work/bin/$name
  done
fi

# The app, on a throwaway Enterm folder but your own home, so the agents find their logins.
[[ -x $root/build/test/Enterm.app/Contents/MacOS/EntermApp ]] || DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer $root/scripts/bundle.sh debug $root/build/test
dbg=$work/dbg
# A plain prompt, so the film shows no user or machine name; PATH still comes from this shell.
mkdir -p $work/zdot && print -r -- "PROMPT='%F{8}%1~%f ❯ '" > $work/zdot/.zshrc
ZDOTDIR=$work/zdot PATH=$work/bin:$PATH ENTERM_DEBUG_DIR=$dbg ENTERM_HOME=$work/home ENTERM_SOCKET=$work/e.sock ENTERM_START_TERMINAL=0 \
  nohup $root/build/test/Enterm.app/Contents/MacOS/EntermApp -AppleLanguages "(en)" > $work/app.log 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null; [[ -f $work/home/daemon.pid ]] && kill $(cat $work/home/daemon.pid) 2>/dev/null; true' EXIT
pause() { perl -e "select(undef,undef,undef,$1)"; }
say() { print -r -- "$1" > $dbg/cmd; kill -USR1 $pid; pause 0.3; }
mark() { print $(( $(date +%s) * 1000 )) $1 >> $work/marks; }
pause 6
say "size 1440 900"
say "theme dark"
pause 1

# The film starts once the race's boxes are on screen, not on the empty window before them.
say "race $app|$task|npm test|$programs"
pause 1.5
say "film $work/frames 0.2"; mark start
pause 4.5
say "film $work/frames 1"; mark racing

# Until every racer has finished (15 minutes at most).
finished() { python3 -c "
import json,sys; d=json.load(open('$work/home/races.json')); r=d['races'][-1]
sys.exit(0 if r['entrants'] and all(e.get('finishedAt') for e in r['entrants']) else 1)" 2>/dev/null; }
for i in {1..900}; do finished && break; pause 1; done
pause 3
say "film $work/frames 0.2"; mark results
say "raceresult"; pause 2
say "racetest"
tested() { python3 -c "
import json,sys; d=json.load(open('$work/home/races.json')); r=d['races'][-1]
sys.exit(0 if all(e.get('tests') in ('passed','failed') for e in r['entrants']) else 1)" 2>/dev/null; }
for i in {1..120}; do tested && break; pause 1; done
pause 3
say "filmstop"; mark end
# Stills for the website and the README: the results with tests, then the replay a few seconds in.
mkdir -p $work/stills
say "shot $work/stills/results.png"; pause 1
say "racereplay"; pause 5
say "shot $work/stills/timeline.png"; pause 1
say "racecard $work/card.png"; pause 1
say "racedrop"; pause 2

# Frames to video: the start and the results at about real speed, the racing squeezed into 12 seconds: 30 in all.
python3 - "$work" <<'EOF'
import os, sys
work = sys.argv[1]
marks = dict((name, int(ms)) for ms, name in (line.split() for line in open(f"{work}/marks")))
frames = sorted(int(f[:-4]) for f in os.listdir(f"{work}/frames") if f.endswith(".png"))
racing = max(1, marks["results"] - marks["racing"])
speed_race = racing / 12000
results = max(1, marks["end"] - marks["results"])
speed_results = max(1, results / 8000)
lines = []
for i, t in enumerate(frames):
    nxt = frames[i + 1] if i + 1 < len(frames) else t + 1500
    span = (nxt - t) / 1000
    if marks["racing"] <= t < marks["results"]: span /= speed_race
    elif t >= marks["results"]: span /= speed_results
    lines += [f"file 'frames/{t}.png'", f"duration {span:.3f}"]
lines += ["file 'card.png'", "duration 4", "file 'card.png'"]
open(f"{work}/list.txt", "w").write("\n".join(lines) + "\n")
EOF
cd $work
ffmpeg -loglevel error -y -f concat -safe 0 -i list.txt \
  -vf "scale=1440:900:force_original_aspect_ratio=decrease,pad=1440:900:(ow-iw)/2:(oh-ih)/2:color=0x0e1113,fps=30,format=yuv420p" \
  -c:v libx264 -crf 22 -preset slow -movflags +faststart enterm-race.mp4
ffmpeg -loglevel error -y -i enterm-race.mp4 -vf "select=eq(n\,60)" -frames:v 1 enterm-race-poster.png
print "Wrote $work/enterm-race.mp4 ($(du -h enterm-race.mp4 | cut -f1), $(ffprobe -v error -show_entries format=duration -of csv=p=0 enterm-race.mp4 | cut -d. -f1) s)"
