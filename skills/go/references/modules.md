# Modules and toolchains

## The go and toolchain lines

The `go` line in `go.mod` is the minimum Go version the module supports. Since Go 1.21 it is
enforced: an older toolchain refuses to build the module or, with the default
`GOTOOLCHAIN=auto`, downloads a newer one. The optional `toolchain` line names the toolchain
to use when this is the main module. It matters only when it is newer than both the `go` line
and the installed toolchain.

`go mod init` writes the installed toolchain's version, patch release included, such as
`go 1.27.4`. That makes everyone who builds the module need that exact release or newer. For a
new module, set the line to the release the code actually needs, such as `go 1.26`, with
`go mod edit -go=1.26`. The floor is the newest language feature or standard library symbol in
use, tests included, and [Go by release](versions.md) says how going below it is reported. A
library that raises its `go` line drops every user on an older Go, so raise it for a feature
the code needs, not to match the machine at hand.

Adding or upgrading a dependency that declares a newer `go` version raises this module's `go`
line. `go get` does that itself and can switch toolchains in the middle of the command, with a
line such as `requires go >= 1.26.0; switching to go1.26.11`. A raised minimum is a
compatibility change for everyone who builds the module:

- Say that the minimum moved and which dependency required it.
- Check the places that pin Go separately, such as CI setup steps, Dockerfiles, version-manager
  files and install notes in the README.
- Keep the repository's habit for the `toolchain` line. If there was none, leave none unless
  a specific patch release is needed. `go mod edit -toolchain=none` removes one. From Go 1.25
  the go command adds none when it raises the `go` line, and drops one the new line overtakes.

`go version` run inside the module reports the toolchain selected for it, which can differ from
the one installed. Report the version that ran.

## Changing dependencies

- Use `go get module@version` with an explicit version, then `go mod tidy`. Let the tools write
  `go.sum`.
- `go mod tidy` reads the import graph only, so it works while the code does not yet
  type-check. That makes it usable in the middle of a migration.
- Tidy keeps direct requirements in one `require` block and `// indirect` ones in another.
  Upgrading one module can raise others. Read the `go.mod` diff and mention the notable ones.
- Prefer the standard library, then a dependency the module already has, before adding a new
  one. Each addition is code to audit and a version to keep current.
- `go list -m -versions module` and `go list -m -u all` report newer versions of the same
  module path only. A new major version has a different path, and sometimes a different
  domain, so check upstream's README or releases for it. See
  [Major-version upgrades](upgrades.md). The exception is a module that never adopted a
  `/vN` path, whose later majors are listed as `v2.0.0+incompatible` and up.
- After removing a dependency, search non-Go files for its path too: docs, scripts and CI.

Checks after a dependency change:

| Check | Shows |
| --- | --- |
| `go mod tidy -diff` | `go.mod` and `go.sum` are tidy. Prints the diff and fails without writing (Go 1.23+). |
| `go mod verify` | Downloaded modules match `go.sum`. |
| `go build ./...` and `go vet ./...` | Every package still type-checks against the new versions. |
| A search for the old import path | No file still names a module that was replaced. |

If the repository vendors its dependencies, run `go mod vendor` and include the result. In a
workspace with `go.work`, run the checks in each module the change touches: `./...` covers
only the module of the current directory. From Go 1.25, `go build work` covers them all.
`GOWORK=off` builds one module as its users will, without its neighbours.

## Reading a dependency

The source at the required version is the authority for signatures, defaults and behaviour.

```sh
go list -m -f '{{.Dir}}' example.com/lib/v2   # directory of a required module
go doc example.com/lib/v2/client.Options      # a type's documentation and fields
go doc -all example.com/lib/v2/client         # everything a package exports
```

For a version the module does not require yet, download it from a scratch module outside the
repository so that the repository's `go.mod` stays untouched:

```sh
cd "$scratch" && go mod init scratch
go mod download -json example.com/lib/v2@v2.3.0   # prints the Dir to read
```

The module directory is read-only and holds what the module's repository holds at that tag,
including its README and any upgrade guide. A nested directory with its own `go.mod`, which
`examples/` often is, belongs to a separate module and is absent. Read it upstream at the same
tag.

## Probing without changing the repository

- Packages under `internal/` cannot be imported from outside the module. To run a throwaway
  test against one, keep the test file elsewhere and map it into the package with an overlay:

  ```sh
  printf '{"Replace":{"%s":"%s"}}\n' "$PWD/internal/app/probe_test.go" "$scratch/probe_test.go" \
    > "$scratch/overlay.json"
  go test -overlay "$scratch/overlay.json" -run TestProbe -v ./internal/app/
  ```

  The package compiles as if the file were there, and the working tree stays clean.
- To compare against the code before a change, build it somewhere else:
  `git archive HEAD | tar -x -C "$scratch/before"`, then `go build` in that directory. A git
  worktree does the same for a commit that is not checked out.
