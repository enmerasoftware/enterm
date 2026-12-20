---
name: release-announcement
description: Turn a changelog, a tag range or a list of merged changes into an announcement people outside the team can read: release notes, a newsletter or an email update. Use when the user asks to announce a release, write release notes for users, or draft a product update email or newsletter.
---

# Release announcement

1. Find what changed: the newest section of `CHANGELOG.md`, or `git log <last tag>..HEAD --format=%s`, or the list the user gives. Read the changes you do not understand before describing them.
2. Sort by what the reader cares about, not by commit order: new things they can do, things that work better, fixes, and anything they must do (migrations, breaking changes) at the very top with the exact steps.
3. Rewrite each item for the user: what they can do now, where to find it, in one or two sentences. Drop internal work (refactors, CI, dependency bumps) unless it changes speed, size or safety in a way you can state with a number from the project.
4. Lead with the one change that matters most and give it a paragraph and, if the project has one, a screenshot or clip. The rest are short bullets.
5. Say how to get it: the download link, the install or update command, the minimum system version. Copy these from the project; do not guess.
6. Thank contributors by the names in the log when the project is open source.
7. For an email or newsletter also give: a subject under 50 characters that names the change, a preview line under 90, and plain-text and Markdown bodies. One call to action.
8. Plain words, no hype, no "we're thrilled". Write in the language the user writes in, and in the others they ask for.
9. Do not send, publish, tag or create a release. Hand over the text.
