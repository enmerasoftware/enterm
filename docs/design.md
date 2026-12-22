# Design Language

Both apps are drawn from one file, [`Sources/EntermCore/DesignTokens.swift`](../Sources/EntermCore/DesignTokens.swift). The Mac's `Theme.swift` and the phone's `Style.swift` turn it into their own colours and fonts. A screen never writes a colour, and on the phone never a gap, a corner, a control height or a symbol of its own.

`python3 scripts/design.py --check` lists anything that strays. CI runs it on every change.

## Text

"Did a program write this, or will it be typed into one?" If so it is monospaced; everything else is the system font. Sizes on the phone come from the iOS text styles, so they follow the person's setting.

| Use | iPhone | Mac |
| --- | --- | --- |
| Screen title in the bar, card title, button | `headline` 17/22 semibold | `section` 15/20 semibold |
| Large question on a first screen | `title` 28/34, `title2` 22/28 semibold | `title` 26/32 semibold |
| Row, setting, message | `body` 17/22 | `body` 13/18 |
| Folder, explanation, picker | `subheadline` 15/20 | `secondary` 12/16 |
| Badge, note, date, command | `footnote` 13/18 | `hint` 11/14 |

## Colour

Every colour is a `Tone`: a dark and a light value. Text reaches 4.5:1 on every ground in both themes; a test checks it.

- **Grounds:** `surface0` page, `surface1` card, `surface2` raised, `field` where the person types.
- **Text:** `text1` what matters, `text2` what explains, `text3` what only hints.
- **Yellow** (`btn`, `need`): the one main action of a screen, and a decision that waits. Never a selection.
- **Orange** (`limit`): limits, and a race entrant that changed existing tests.
- **Red** (`err`, on `errFill`): errors, refusing, and actions that cannot be undone.
- **Green** (`add`): alive, passed, added.

## Space, corners, heights

| `Space` | | `Radius` (phone) | | `Height` | |
| --- | --- | --- | --- | --- | --- |
| `xxs` 2 | a title and its line | `small` 6 | badge | `badge` 24 | badge |
| `xs` 4 | inside a control | `control` 12 | button, field, picker, command | `line` 32 | text line, chip |
| `s` 8 | things that belong together | `card` 12 | card, group, bubble | `choice` 40 | inside a picker |
| `m` 12 | inside a card | `pill` 30 | writing line | `touch` 44 | anything touched, at least |
| `l` 16 | page edge | | | `row` 52 | tall row |
| `xl` 24, `xxl` 32 | between sections | | | `bar` 56 | top bar |

The Mac is denser: its controls use 6, its cards 8 and what floats 12.

## Shared parts on the phone

| Need | Use |
| --- | --- |
| Main or neutral action, or one that refuses or cannot be undone | `ActionButton` (`.primary`, `.outline`, `.destructive`); one `.primary` per screen |
| Two actions side by side | `ButtonPair`: the main one on the right, on top under large text |
| A main action that is not full width, or floats | `PillButton` |
| A line to write to an agent | `WritingLine` (its arrow is `SendButton`) |
| Round control in the top bar | `CircleControl` inside `TopBar`, `ShellTitle` or `RouteHeader` |
| Card or any ground like it | `Card`, `.cardGround()` |
| Rows that belong together | `NavGroup` with `NavRow`, `ValueRow`, `SwitchRow`, `PickRow`, `ChoiceRow` |
| Two to four short choices | `Choice` |
| Five or more, or long ones | `MenuRow` |
| Text entry | `InputField` |
| Status | `StatusText` |
| A page with nothing to show | `EmptyPage`, always centred in the room it has |
| A list with nothing, on a page that shows more | `EmptyNote` |

## Symbols

All are Apple's SF Symbols, named in `Icon` by what they mean (`Icon.races`, not `flag.checkered`), so one meaning has one symbol everywhere. A button that is only a symbol has an accessibility label.
