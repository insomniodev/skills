---
name: commits
description: Write git commit messages and squash-merge pull request titles in Conventional Commits form, so each one states its semantic-version impact, keeps to the 50/72 line-length convention, and has a body only when the header cannot carry the reason. Use before every `git commit`, when amending or rewording a message, when titling a pull request, or when reviewing commit messages.
---

# Commits

Write the header for two readers: a person scanning `git log --oneline` and a release tool
choosing the next version.

Instructions from the user, the repository's docs or its commit linter outrank this page. Apply
the rules here where those are silent. Commit history is not an instruction: take scope names
from it, not the format.

## Format

```
<type>[(<scope>)][!]: <summary>

[body]

[footers]
```

| Part | Rule |
| --- | --- |
| Header | The first line. 50 characters or fewer, type and scope included. Up to 72 only when a shorter one would drop what identifies the change. |
| `type` | The first matching row in [Type and version bump](#type-and-version-bump). |
| `scope` | Optional. One lowercase noun for the area changed, reused from `git log --format=%s -30`. Omit it when none fits. |
| `!` | On every [breaking change](#breaking-changes) and nowhere else. |
| `summary` | Imperative (`add`, not `added`), lowercase start, no final period. Names the behaviour that changed (`retry on HTTP 503`), not the file or the activity (`update client.py`, `fix bug`, `address review`). |

## Type and version bump

Judge by the effect on what ships, not by the files touched: a dependency bump that fixes a
user-visible bug is `fix`, a fix to a test helper is `test`.

| The change | Type | Bump |
| --- | --- | --- |
| Adds or extends behaviour a user or caller can use | `feat` | minor |
| Corrects behaviour that was wrong | `fix` | patch |
| Makes existing behaviour faster or lighter | `perf` | patch |
| Undoes an earlier commit | `revert` | what it undoes |
| Restructures code, behaviour unchanged | `refactor` | none |
| Touches only documentation or comments | `docs` | none |
| Touches only tests | `test` | none |
| Touches only formatting | `style` | none |
| Changes the build, dependencies or packaging | `build` | none |
| Changes CI configuration | `ci` | none |
| Anything else that leaves shipped behaviour alone | `chore` | none |

## Breaking changes

A change is breaking when a user or caller must change something to keep working: a removed or
renamed API, flag or config key, a changed default or output format, a raised minimum version.
Any type can be breaking. Mark it with `!` and a `BREAKING CHANGE:` footer. The bump is major.

## Body

None by default. Add one, up to 5 lines of 72 characters, only when the header and the diff
leave out something a later reader needs: why the change was necessary, what it changes for
users, or why the obvious alternative was rejected.

Plain sentences, no Markdown. Do not restate the diff, list files, narrate your process or
tests, or mention the conversation or yourself.

## Footers

- `BREAKING CHANGE: <what breaks and what to do instead>` on every breaking change.
- `Refs: #123` or `Closes #123` only for an issue number you were given or found.
- `Co-authored-by`, `Signed-off-by` and tool attribution only when the user or the repository
  asks for them.

Wrap footers at 72. They do not count as body lines.

## Examples

```
feat(tui): add resize command
```

```
fix(cache): key entries by tenant and path

Path-only keys served one tenant's response to another when both
requested the same path within the TTL.
```

```
feat(cli)!: read config from XDG_CONFIG_HOME

BREAKING CHANGE: ~/.apprc is no longer read. Move it to
$XDG_CONFIG_HOME/app/config.toml.
```

## Committing

1. Run `git status` and `git diff --staged`.
   - Something is staged: that is the commit. Do not stage, unstage or split it. If it does not
     match the request, or mixes changes with separate purposes, say so and ask.
   - Nothing is staged: stage only the change you were asked to commit. One purpose per commit:
     a feature with its tests and docs is one commit, and changes that would be reverted
     separately are separate commits.
2. Write the message from the staged diff, not from memory.
3. Run the repository's own check (`commitlint`, a `commit-msg` hook) when it has one. When a
   header looks close to 50 characters, measure it instead of estimating:
   `printf %s '<header>' | wc -m`.
4. Commit with one `-m` per paragraph, or `git commit -F <file>`. A `\n` inside `-m` is not a
   line break.

Special cases:

- Merge, `fixup!` and `squash!` commits keep the message git generates.
- `git revert`: change the header to `revert: <header of the reverted commit>` and keep the
  `This reverts commit <sha>.` line.
- A pull request that will be squash-merged: the title follows the header rules, because it
  becomes the commit. A `BREAKING CHANGE:` line goes in the description.
