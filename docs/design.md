# Design Language

Both apps are drawn from one file, [`Sources/EntermCore/DesignTokens.swift`](../Sources/EntermCore/DesignTokens.swift). The Mac's `Theme.swift` and the phone's `Style.swift` turn it into their own colours and fonts. A screen never writes a colour, and on the phone never a gap, a corner, a control height or a symbol of its own.

`python3 scripts/design.py --check` lists anything that strays. CI runs it on every change.

The phone aims for calm: few things on a screen, large type, room around everything, no outlines. A card stands out by its colour alone. The first screen shows what waits for the person and what runs, and decisions are taken right there.

## Text

"Did a program write this, or will it be typed into one?" If so it is monospaced; everything else is the system font. Sizes on the phone come from the iOS text styles, so they follow the person's setting.

| Use | iPhone | Mac |
| --- | --- | --- |
| Name of the first screen | `largeTitle` 34/41 bold | `title` 26/32 semibold |
| Large question, a race's task | `title` 28/34, `title2` 22/28 bold | `title` 26/32 semibold |
| Title in the bar, heading over a group | `title3` 20/25 semibold | `section` 15/20 semibold |
| Card title, button | `headline` 17/22 semibold | `section` 15/20 semibold |
| Row, setting, message | `body` 17/22 | `body` 13/18 |
| Folder, explanation, command | `subheadline` 15/20 | `secondary` 12/16 |
| Badge, small note, date | `footnote` 13/18 | `hint` 11/14 |

## Colour

Every colour is a `Tone`: a dark and a light value. Text reaches 4.5:1 on every ground in both themes; a test checks it.

- **Grounds:** on the phone `page`, `panel` (card), `raised` (field) and `well` (a command cut into a card); on the Mac `surface0` to `surface3` and `field`.
- **Text:** `text1` what matters, `text2` what explains, `text3` what only hints, and a button that cannot be used yet.
- **Yellow** (`btn`, `need`): the one main action of a card or screen, and a decision that waits. Never a selection.
- **Orange** (`limit`): limits, and a race entrant that changed existing tests.
- **Red** (`err`, on `errFill`): errors, refusing, and actions that cannot be undone.
- **Green** (`add`): alive, passed, added, chosen.

## Space, corners, heights

| `Space` | | `Radius` (phone) | | `Height` | |
| --- | --- | --- | --- | --- | --- |
| `xs` 4, `s` 8 | inside a control | `small` 8 | badge | `badge` 24 | badge |
| `m` 12 | things that belong together | `inner` 14 | what sits inside a card | `touch` 44 | anything touched, at least |
| `l` 16 | inside a row | `control` 20 | button, field, picker | `round` 48 | round control |
| `page` 20 | page edge, inside a card | `card` 20 | card, group, bubble | `button` 54 | button, field |
| `xl` 24, `xxl` 32 | between sections | `pill` 32 | writing line | `row` 64 | row of a group |

A button has the same corner as the card it sits on. The Mac is denser: `MacRadius` gives its controls 6, its cards 8 and what floats 12.

## Shared parts on the phone

| Need | Use |
| --- | --- |
| Main or neutral action, or one that refuses or cannot be undone | `ActionButton` (`.primary`, `.outline`, `.destructive`) |
| Two actions side by side | `ButtonPair`: the main one on the right, on top under large text |
| A line to write to an agent | `WritingLine` (its arrow is `SendButton`) |
| Top of a screen | `Page` with a `TopBar`, `ShellTitle` or `RouteHeader`, with `CircleControl` |
| What stays while the page scrolls | `.pinned(.top)`, `.pinned(.bottom)`: the page goes under it and blurs; it never has a ground of its own |
| Card or any ground like it | `Card`, `.cardGround()` |
| A command shown in a card | `CommandWell` |
| Rows that belong together | `NavGroup` with `NavRow`, `MenuRow`, `ValueRow`, `SwitchRow`, `PickRow` |
| Symbol at the start of a row | `Tile` |
| Two to four short choices | `Choice` |
| Five or more, or long ones | `MenuRow`; in the new session sheet `Chip` |
| Text entry | `InputField` |
| How a session is doing | `StatusLine`, in a card's corner `StatusText` |
| A page with nothing to show | `EmptyPage`, always centred in the room it has |
| A list with nothing, on a page that shows more | `EmptyNote` |

## Words

A title or a button starts each word with a capital in Turkish and has no full stop. An error, a note or an explanation is a sentence: one capital, and a full stop at the end. It says what happened or what to do, not which part of the program failed.

## Symbols

All are Apple's SF Symbols, named in `Icon` by what they mean (`Icon.races`, not `flag.checkered`), so one meaning has one symbol everywhere. A button that is only a symbol has an accessibility label.
