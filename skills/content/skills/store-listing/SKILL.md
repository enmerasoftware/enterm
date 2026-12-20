---
name: store-listing
description: Write or improve App Store and Google Play listing text: name, subtitle, keywords, short and full description, promotional text and what's new. Use when the user asks for store listing copy, app description, ASO text or release notes for a store.
---

# Store listing

Read the project first (README, the screens, the changelog, the current listing under `fastlane/metadata` if there is one) so the copy describes what the app really does. Write in each language the user asks for; do not machine-translate idioms, rewrite them.

Limits, counted before you answer:

- App Store: name 30, subtitle 30, keywords 100 (comma-separated, no spaces after commas), promotional text 170, description 4,000, what's new 4,000.
- Google Play: title 30, short description 80, full description 4,000, release notes 500.

1. Name and subtitle: the app's name plus the plainest words for what it does. No "best", "#1", prices or other apps' names; both stores reject them.
2. App Store keywords: single words people search for, no repeats of words already in the name or subtitle, no plurals of a word already there, no competitor names. Use all 100 characters.
3. Description: the first three lines are what shows before "more", so they say what the app does and for whom. Then short paragraphs or a few plain bullets per feature, then what it costs and what it needs. No keyword stuffing; on Google Play the description is indexed, so use the real search phrases naturally once or twice.
4. What's new: what changed for the user, most useful first, in their words. "Fixed a crash when opening a note from a notification", not "bug fixes and improvements".
5. Do not claim anything about privacy, health, money or awards that the project does not back up.
6. Output a table per language with each field, its text and `used/limit`. If `fastlane/metadata` exists, offer to write the files there; do not upload or submit.
