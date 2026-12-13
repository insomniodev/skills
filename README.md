# skills

Skills for Claude, Codex and ChatGPT, packaged as the `insomnio` plugin. Each skill describes
how to design, write, test and finish a particular kind of work.

## Skills

| Skill                                  | Use it for                                                                   |
| -------------------------------------- | ---------------------------------------------------------------------------- |
| [commits](skills/commits/)             | Writing Conventional Commits messages: 50/72 lengths, bodies when needed     |
| [go](skills/go/)                       | Writing, testing and reviewing Go, including concurrency, CLIs and modules   |
| [rust](skills/rust/)                   | Writing, testing and reviewing Rust, including borrowing, concurrency, FFI   |
| [terminal-apps](skills/terminal-apps/) | Building, testing and driving CLIs and TUIs in a real terminal through tmux  |

Each skill's `SKILL.md` states when it applies, in its `description`, and links the reference
pages it loads on demand.

## Use

### Codex

From the repository root, link the Rust skill into your personal skills directory.

```sh
mkdir -p ~/.agents/skills
ln -s "$PWD/skills/rust" ~/.agents/skills/rust
```

Type `$rust` in Codex to select it explicitly, or ask for a Rust code review and let Codex
select it by description. The link picks up edits from this checkout.
[Codex skill discovery](https://learn.chatgpt.com/docs/build-skills#where-codex-loads-local-skills)

### ChatGPT

For a workspace plugin, build the ZIP from the repository root. It includes the skill and its
reference pages.

```sh
python3 -m zipfile -c insomnio.zip plugin.json skills
```

A workspace owner or administrator with upload access can select **Plugins → Add → Upload plugin**
in the ChatGPT admin console and choose `insomnio.zip`.
[ChatGPT plugin uploads](https://help.openai.com/en/articles/20001256-plugins-in-chatgpt)

### Claude

Pick one of these per machine. With both, the same skill loads twice under two names.

**From a checkout**, where edits take effect at once. Link each skill into the personal skills
folder:

```sh
ln -s "$PWD/skills/rust" ~/.claude/skills/rust
```

**As an installed plugin**, on a machine that only uses the skills:

```sh
claude plugin marketplace add insomniodev/skills
claude plugin install insomnio@insomniodev
```

The skill is then named `insomnio:rust`. An installed plugin is a copy, so fetch later changes
with `claude plugin update insomnio@insomniodev`.

## Layout

| Path                              | Holds                                                       |
| --------------------------------- | ----------------------------------------------------------- |
| `plugin.json`                     | Portable plugin manifest for Codex and ChatGPT              |
| `.claude-plugin/plugin.json`      | The plugin's name and description                           |
| `.claude-plugin/marketplace.json` | The listing that lets this repository be added as a source |
| `skills/<name>/SKILL.md`          | One skill: when it applies and its core rules               |
| `skills/<name>/references/`       | Pages the skill reads only when a task needs them           |

## Check

```sh
claude plugin validate .
```

## License

[MIT](LICENSE)
