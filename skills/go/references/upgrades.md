# Major-version upgrades

A new major version of a Go module is a different module. Its import path ends in `/v2` or
higher and may move to another domain. Both versions can sit in one build, but a type from the
old one is never the same type as its namesake in the new one, so values cannot cross between
them.

## Scope

- Find the target from upstream's README or releases. `go list -m -u` on the old path does not
  show it, as [Modules and toolchains](modules.md) explains.
- List every import of the old path. Companion modules that expose the upgraded module's types
  have to move in the same change. Their `go.mod` says which versions go together.
- Read upstream's upgrade guide and the source at the target version. Both are in the module
  directory once it is downloaded.
- Record a baseline before changing anything: the build and tests pass, and for behaviour the
  tests do not cover, the output of the old build on fixed inputs.

## Order of work

1. **Paths and requirements.** Rewrite the import paths, `go get` the new modules at explicit
   versions, run `go mod tidy`, then `gofmt`, since a changed path can change import order.
   This step is mechanical. Keep it to import lines and `go.mod` so it can be checked by diff.
2. **Compile errors.** `go build ./...` now lists the call sites whose signatures changed.
   Packages that do not import each other can be fixed independently, each checked with
   `go build ./path/` and `go vet ./path/`. Settle anything they share first, such as a
   message type or a method the parent calls.
3. **Differences that compile.** Look for these deliberately, because nothing else will report
   them. The next section covers how.
4. **Finish.** Search for the old paths and for identifiers the guide lists as removed. Run the
   dependency checks in [Modules and toolchains](modules.md). Update files outside Go that
   name the old version, and regenerate checked-in artefacts such as golden files or demo
   recordings, or report them as stale.

## Differences that compile

| Kind | Example | How it shows |
| --- | --- | --- |
| A default changed | A client that now retries, or a decoder that now rejects unknown fields | Requests repeat, or input that was accepted fails |
| An option kept its name and changed meaning | A timeout that now covers the whole call and not each attempt, or a width that now includes the border | Calls end early, or a column is one cell narrower |
| Something automatic became explicit | Detection the library did on its own that now needs a call or an event | Output stays on the built-in default |
| A value is fixed at construction | Settings copied into a child when the parent is created | Changing the parent later leaves the child unchanged |
| An event or type was split | One key event that became press and release | A handler fires twice, or never |
| An error changed | A sentinel replaced by a typed error, or newly wrapped | An `errors.Is` or `==` branch stops matching |
| A zero value changed meaning | Zero that meant "no limit" and now means "default limit" | Behaviour changes only for callers that left the field unset |

To find them:

- For each function, type and option the code uses, read its section of the guide and compare
  its old and new source. Both versions are in the module cache.
- Run the old and new builds on the same inputs and compare the output. Compare raw bytes when
  the format is the contract. Normalise first when two encodings mean the same thing, such as
  two spellings of a terminal reset.
- Exercise each path into the changed code separately: each command or endpoint, each kind of
  input event, each mode the program can start in, and the failure paths.

For each difference, decide between restoring the old behaviour and adopting the new one. The
default is to preserve what users see. Where upstream changed a cosmetic default, keeping
theirs is reasonable. Report every difference and the choice made for it.
