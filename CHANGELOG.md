# Changelog

All notable changes to Enterm are recorded in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Enterm uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). While the version is below 1.0.0, a minor
release (0.x.0) may change behaviour that earlier versions relied on; patch releases only add and fix.

Downloads and the signed update feed for every version are on the
[releases page](https://github.com/enmerasoftware/enterm/releases).

## [Unreleased]

### Added

- iPhone: Enterm Pro, a monthly subscription bought through the App Store. Pairing, the session list and notifications are free; opening a session, answering requests, starting work, the canvas, races, team, usage and the Lock Screen status need Pro. The Mac app stays free, with every feature. [What is free and what is not](docs/phone.md#free-and-enterm-pro).

### Fixed

- iPhone: opening the app again no longer leaves a second status on the Lock Screen beside the first.
- iPhone in English: the name of the permission in a request was still in Turkish ("Push ve Deploy").
- iPhone: the sample screens are in one language, show a fuller conversation and are never locked.

## [0.1.14] - 2026-12-25

### Fixed

- **All Projects** shows what is in the boxes at any window size. With five or more sessions in a smaller window every box was empty except for its name. The text now stays readable and the lines get shorter instead.
- A session that is alone on the canvas no longer shows only its name when the canvas was zoomed out before.

## [0.1.13] - 2026-12-24

### Fixed

- In English, the name of the permission in a request was still in Turkish ("Push ve Deploy"), as was the permission of a link between two sessions.

## [0.1.12] - 2026-12-24

### Fixed

- The button for a new version appears while Enterm stays open. Enterm looked only when it was opened, so a Mac that keeps it open for days heard of a new version up to a day late. It now also looks when you come back to it, at most once an hour.

## [0.1.11] - 2026-12-24

### Added

- An anonymous usage count, only with your permission. Enterm asks once. With a yes it sends, at most once a day, its version, that it was opened and which parts were used, to Enterm's own server. There is no id in it, and no command, file name or conversation. Settings → About turns it off or on; the [FAQ](docs/faq.md#what-data-leaves-my-mac-is-there-telemetry) shows a whole report.
- iPhone: the same question once on the home screen, and a switch in Settings.

### Changed

- iPhone: the first screen opens like the Mac's welcome. A line comes down past the agents, turns and ends at the blinking cursor. It stands still when the phone asks for less motion. The app opens on its own dark ground instead of a white page.
- iPhone: what scrolls goes under the header and the writing line and blurs there, with the scroll edge effect of iOS 26. Before, lists were cut off in a straight line. Earlier iOS versions fade the page out instead.
- iPhone: the Live Activity on the Lock Screen and in the Dynamic Island has a new layout: the session that matters most with its state, large, and how many agents wait and work beside it. A picture that is no longer fresh says so.
- Errors and notes on the phone are written as sentences. In the sample screens, a part that needs a computer says so calmly and leads to pairing.

### Fixed

- iPhone: the Live Activity is in English on an English phone; the state and the counts were always Turkish.

## [0.1.10] - 2026-12-24

### Changed

- The iPhone app has a calmer, roomier design: one first screen with what waits for you and what is running, a New Session sheet, larger type and controls, and one design language shared with the Mac ([docs/design.md](docs/design.md)).
- iPhone: a pull from the left edge goes back one screen, over the terminal too.
- iPhone: a conversation stays where you are reading when something new comes in; a New Message button takes you to the end.
- iPhone: closing a session asks first, as on the Mac. Merging a race's winner and dropping a race ask for Face ID.
- The model of a team member, and the model and effort of a new session on the phone, are offered for Claude Code only. The other programs start with their own settings and ignored what was chosen there. Fable is in the phone's model list.

### Fixed

- When two sessions wait at a limit, a choice made on the phone can no longer act on the other session, or on the dialog open on the Mac. If the choices have changed since the phone showed them, nothing runs and the phone says so.
- iPhone: a conversation no longer stops updating after the connection drops or the phone sleeps. A question that gets no answer ends after 15 seconds, and a link that looks alive but stays silent is replaced at once.
- iPhone: the task you typed is kept until the Mac has taken it. Before, it was gone when Face ID was refused, the start failed or another screen was opened. A reply you have not sent yet is kept per session, and nothing is sent while there is no connection.
- iPhone: a terminal with only a few lines no longer opens on an empty black screen, and returning to a session no longer leaves the terminal blank.
- iPhone: a note on a change is submitted to the agent instead of sometimes staying in its input line.
- iPhone: the Face ID prompt, the buttons under a notification and the VoiceOver labels are in the app's language.

## [0.1.9] - 2026-12-22

### Fixed

- An agent no longer waits behind its own finished test run. Enterm lets one heavy command (tests, builds) run at a time; when a program did not report that its command had ended, as Codex sometimes does not, its next test run stood in line behind the old one for up to nine and a half minutes. The agent's next step now gives the turn back.
- "⚠ Changed existing tests" on the race results no longer appears when an agent only added a new test to an existing test file. It is shown when lines that were there at the start were changed or removed.

## [0.1.8] - 2026-12-22

### Added

- Race results warn when an entrant changed or deleted a test file that was in the repository when the race began: "⚠ Changed existing tests", with the files named. Tests the agent added are not flagged. The check is repeated right before your test command runs, so a passing result that rests on rewritten tests is visible before you merge.

## [0.1.7] - 2026-12-22

### Added

- **Content** skill pack: blog posts, social posts with each platform's limits, App Store and Google Play listing text, release announcements and proofreading in English or Turkish. Switch it on under Settings → Skill Packs, or add it from the Library.

### Fixed

- A prompt given to Claude Code (Run from the Library, a race, a task from the command bar) starts the session on a fresh install. With no skill pack switched on and no model chosen, the prompt came right after `--mcp-config`, Claude Code read it as a second configuration file and stopped with "Invalid MCP configuration".
- A Codex session that stops to ask on its own screen (trusting a folder, reviewing hooks, running a command outside its sandbox) shows Needs Approval and counts in Approvals; before, it stayed Running while it waited for you.
- The share card and the shared page show the same time as the results page; they rounded to the nearest second while the page rounded down, so the two could differ by one.
- The race clock measures the agent, not you: it stops while a box waits in Needs Approval (trusting a new folder, allowing a command) and runs again when you answer. Before, a slow answer to Claude Code's or Codex's folder question was counted as the agent's time. The lane shows ⏸ while the clock is stopped, and the standings go by each agent's own time.
- The first screen says what Enterm is for: one task, three AI agents, your tests as the referee.
- After the computer restarts, Resume and Resume All bring every session back in the area it was in, at its place on the canvas and in its group, and the area that was on screen is on screen again. Before, every session after the first landed in whichever area was open.

## [0.1.6] - 2026-12-12

### Added

- **Library**: prompts, race tasks and skill packs shared in [`library/`](library). Browse, search, save, run a prompt in a new session with one click, race a task, review a skill pack's files and add it, share your own prompt from the app: it appears at once on the community shelf, for everyone and on the website, marked unreviewed until a maintainer reviews it. Like and report community items; fill in `${blanks}` before a prompt runs. See [docs/library.md](docs/library.md).
- **Website** at [enterm.enmeraapps.com](https://enterm.enmeraapps.com), with the Library on the web; one small Node server (`site/`) serves it and the community shelf next to the phone relay.
- **Design Check**: runs [ai-design-check](https://github.com/enmerasoftware/ai-design-check) on the focused project, lists findings by file and area, previews and applies mechanical fixes, scans the running page, fixes with an agent, or starts a design race with the checker as the test. See [docs/design-check.md](docs/design-check.md).
- Skill packs added from the Library are given to new Claude Code sessions next to the shipped ones.
- **Share Result** on a race's results page: copy a card of the outcome to paste into a post, or publish it as a page on the website with its own link preview; only the task, times, line counts and test results are sent.
- `enterm://library/<id>` opens the Library on an item; the website's "Open in Enterm" uses it.

### Fixed

- The New Session menu also offers New Project. With a single session open there are no project tabs and no plus beside them, so the only button in sight added the session to the project already open.
- A Codex racer whose hooks are not trusted finishes when its turn ends; before, it was never seen running and never finished.
- A Gemini racer no longer finishes while it is silently thinking: once Gemini's hooks report, its screen is not used to guess its state, and a program read only from its screen must stay quiet 20 seconds before it counts as finished.

## [0.1.5] - 2026-11-23

### Added

- Race: give one task to two or three agents, each in its own git worktree. Live lanes, medals, test
  results per entrant, and merging the winner in one click, also from the phone.
- Timeline: an animated replay of what each agent did, read from its transcript. It can be exported as a
  single HTML file to share.
- English interface on Mac and iPhone, with a language choice in Settings.
- Each project tab remembers its own pan and zoom; pinch and ⌘-scroll to zoom.

### Changed

- Cleaner Mac and iPhone screens: symmetric headers, grouped settings, a tidier details pane and short
  notes in the status line.

### Security

- Updates are signed with a new Sparkle key. Version 0.1.4 cannot verify updates signed with it, so if you
  run 0.1.4, download this version once by hand; later updates arrive in the app as before.

## [0.1.4] - 2026-11-11

### Added

- Claude Code and Codex sessions open as a conversation on the phone: messages, tool steps and a reply box.
  The button at the top right switches to the terminal.

### Changed

- The Mac's terminal no longer shrinks while the phone is looking at a session; the phone shows the Mac's
  size and scrolls it.
- Redesigned phone pairing screen: numbered steps, a large comparison number and a one-line relay setting.
- The relay address defaults to `wss://enterm.enmeraapps.com`.

### Fixed

- Leading and trailing spaces in the relay address are ignored.

## [0.1.3] - 2026-11-10

### Added

- Agents can run the canvas: open boxes, teams and worktrees, add board cards, and show a note or a page.
  Opening a box needs your approval.
- A box shows the port its session listens on (for example `:3000`), the conversation title and the
  `/loop` schedule.
- Settings gained Skill Packs (software, video, image) and a described list of Claude Code commands.
- Gemini, opencode, Copilot and Cursor report their status to Enterm.
- Android emulator in the simulator box.
- `enterm://` links.

### Changed

- Boxes move freely in the All Projects view; the tab of an enlarged box shows as selected.
- Menus were reorganised, and the details pane opens over the canvas.

## [0.1.2] - 2026-11-09

### Added

- Update check in Settings › About. A mark appears at the top right while a new version is waiting.

## [0.1.1] - 2026-11-09

### Added

- Usage limits are shown as bars, with the weekly reset date.
- URLs and paths in the terminal are clickable.
- A queued session announces itself in the middle of the screen.
- A system notification arrives when a job finishes.

### Changed

- The All Projects view is simpler, and tabs no longer widen on hover.

## [0.1.0] - 2026-11-09

### Added

- First public release of Enterm: terminals, agents and notes on one canvas. Shipped as a DMG notarized by
  Apple; later versions update from inside the app.

[Unreleased]: https://github.com/enmerasoftware/enterm/compare/v0.1.14...HEAD
[0.1.14]: https://github.com/enmerasoftware/enterm/compare/v0.1.13...v0.1.14
[0.1.13]: https://github.com/enmerasoftware/enterm/compare/v0.1.12...v0.1.13
[0.1.12]: https://github.com/enmerasoftware/enterm/compare/v0.1.11...v0.1.12
[0.1.11]: https://github.com/enmerasoftware/enterm/compare/v0.1.10...v0.1.11
[0.1.10]: https://github.com/enmerasoftware/enterm/compare/v0.1.9...v0.1.10
[0.1.9]: https://github.com/enmerasoftware/enterm/compare/v0.1.8...v0.1.9
[0.1.8]: https://github.com/enmerasoftware/enterm/compare/v0.1.7...v0.1.8
[0.1.7]: https://github.com/enmerasoftware/enterm/compare/v0.1.6...v0.1.7
[0.1.6]: https://github.com/enmerasoftware/enterm/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/enmerasoftware/enterm/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/enmerasoftware/enterm/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/enmerasoftware/enterm/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/enmerasoftware/enterm/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/enmerasoftware/enterm/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/enmerasoftware/enterm/releases/tag/v0.1.0
