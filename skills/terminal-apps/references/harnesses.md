# TUI test harnesses

A harness runs the program's model or widgets inside the test process at a fixed terminal size.
It is fast and deterministic, and it can assert on internal state as well as rendered output. It
fakes the terminal, so raw mode, signals, TTY detection and real resizes still need a pass with
`scripts/tui`. Match the API to the framework version in the project's lockfile: the calls below
were checked against the current docs in December 2026.

Test state changes as plain function calls where the framework allows it, such as an update or
key-handling function that takes an event and returns the new state. Use the harness for flows
that cross several events and for what the screen shows.

## Bubble Tea (Go)

`teatest` runs a whole program. Import `github.com/charmbracelet/x/exp/teatest` for Bubble Tea
v1, or `github.com/charmbracelet/x/exp/teatest/v2` for v2 (`charm.land/bubbletea/v2`), which
adds `WithProgramOptions`. Both are experimental and published as pseudo-versions.

```go
tm := teatest.NewTestModel(t, newModel(), teatest.WithInitialTermSize(80, 24))
tm.Type("hello")
tm.Send(tea.KeyMsg{Type: tea.KeyEnter}) // v1 key message
teatest.WaitFor(t, tm.Output(), func(b []byte) bool {
	return bytes.Contains(b, []byte("saved"))
}, teatest.WithDuration(3*time.Second))
tm.Quit()

final := tm.FinalModel(t, teatest.WithFinalTimeout(3*time.Second)).(model)
// assert on final's fields

out, err := io.ReadAll(tm.FinalOutput(t))
if err != nil {
	t.Fatal(err)
}
teatest.RequireEqualOutput(t, out) // golden file; regenerate with go test -update
```

- `WaitFor` reads from `Output()`, so its bytes are not seen again by a later wait. Wait for
  each state in order.
- The golden file holds raw terminal output, escape sequences included. Fix the colour profile
  for tests so a different `TERM` on another machine does not change it.

## Textual (Python)

`run_test` starts the app headless and returns a `Pilot`. Every `Pilot` method is async. Tests
need `pytest-asyncio`, with `@pytest.mark.asyncio` or `asyncio_mode = auto`.

```python
@pytest.mark.asyncio
async def test_save():
    app = MyApp()
    async with app.run_test(size=(80, 24)) as pilot:
        await pilot.press("j", "enter")
        await pilot.click("#save")         # a selector or widget
        await pilot.resize_terminal(60, 20)
        await pilot.pause()                # let pending messages settle
        assert app.query_one("#status").has_class("saved")
```

`Pilot` also has `hover`, `double_click`, `mouse_down` and `mouse_up`, so mouse flows can be
tested here rather than through tmux.

Snapshot tests come from `pytest-textual-snapshot`. The `snap_compare` fixture renders the app
to an SVG and compares it with the stored one, including colour:

```python
def test_layout(snap_compare):
    assert snap_compare("path/to/app.py", press=["1", "2"], terminal_size=(80, 24))
```

`run_before=` takes an `async def run_before(pilot)` for setup beyond key presses. The first
run fails until snapshots exist. Create or accept changes with `pytest --snapshot-update`, and
review the diff before accepting.

## Ratatui (Rust)

Ratatui does not own the event loop, so test key handling as plain Rust. For rendering, test a
widget against a `Buffer` and reserve `TestBackend` for whole-screen tests.

```rust
#[test]
fn renders_status_line() {
    let area = Rect::new(0, 0, 12, 1);
    let mut buf = Buffer::empty(area);
    status.render(area, &mut buf); // Widget trait in scope
    assert_eq!(buf, Buffer::with_lines(["ready       "]));
}

#[test]
fn renders_app() {
    let mut terminal = Terminal::new(TestBackend::new(80, 20)).unwrap();
    terminal.draw(|frame| frame.render_widget(&app, frame.area())).unwrap();
    insta::assert_snapshot!(terminal.backend()); // review with cargo insta review
}
```

- `terminal.backend().assert_buffer_lines([...])` asserts the whole screen inline when a
  snapshot file is too much.
- `TestBackend::resize(w, h)` checks other sizes. It takes `&mut self`.
- Snapshots of `TestBackend` are text only and do not check colour. Assert on `Buffer` cells'
  styles, or capture with `snap --ansi` in `scripts/tui`, when colour matters.
