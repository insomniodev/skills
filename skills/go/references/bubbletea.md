# Bubble Tea, Bubbles and Lip Gloss

Version 2 of the three libraries lives at `charm.land/bubbletea/v2`, `charm.land/bubbles/v2`
and `charm.land/lipgloss/v2`. Version 1 lives under `github.com/charmbracelet/`. They move
together: Bubbles v2 requires Bubble Tea v2 and Lip Gloss v2. Much published code is v1, so
check `go.mod` for the version in use and read `UPGRADE_GUIDE_V2.md` in each module's
directory before relying on a signature. This page describes v2.

## Structure

- The root model implements `Init() tea.Cmd`, `Update(tea.Msg) (tea.Model, tea.Cmd)` and
  `View() tea.View`. Terminal state is declared on the returned view, with fields such as
  `AltScreen`, `MouseMode`, `ReportFocus`, `WindowTitle` and `Cursor`. The program options and
  commands that set these in v1 are gone.
- Child components follow the Bubbles shape: `Update(tea.Msg) (Model, tea.Cmd)` and
  `View() string`. The root joins their strings into one `tea.View` and is the only place
  that sets terminal state.
- Models are values. Assign every result back, as in `m.list, cmd = m.list.Update(msg)`.
- `Update` runs on the event loop. Do I/O in a `tea.Cmd` that returns a message, and give
  failures their own message type. `tea.Batch` runs commands concurrently and `tea.Sequence`
  in order.
- Send messages about the environment, `tea.WindowSizeMsg` and `tea.BackgroundColorMsg`, to
  every child, including those not on screen, so a child is correct when it is shown. Route
  other messages to the active child.
- `tea.WindowSizeMsg` arrives after the program starts. `View` needs something to show before
  it, and nothing in a constructor can depend on the size.
- Standard output is the screen. Write logs to a file, with `tea.LogToFile` or a writer the
  model holds.

## Messages

- Match shortcuts on `tea.KeyPressMsg`. `tea.KeyMsg` is an interface that also covers key
  releases, so a handler on it can fire twice in terminals that report them.
  `key.Matches(msg, binding)` accepts either.
- `msg.String()` gives names such as `"enter"`, `"esc"`, `"ctrl+c"` and `"space"`. The space
  bar was `" "` in v1.
- Mouse input arrives as `tea.MouseClickMsg`, `tea.MouseReleaseMsg`, `tea.MouseWheelMsg` and
  `tea.MouseMotionMsg`, and only when the view sets `MouseMode`.

## Light and dark backgrounds

The libraries no longer detect the terminal background. Default styles are dark, and style
constructors take `isDark bool`.

- Return `tea.RequestBackgroundColor` from the root `Init`, batched with whatever else it
  starts. Handle `tea.BackgroundColorMsg` and pass `msg.IsDark()` to each component's styles:
  `help.DefaultStyles`, `list.DefaultStyles`, `list.NewDefaultItemStyles` and
  `textinput.DefaultStyles`.
- The reply can arrive before or after the first `tea.WindowSizeMsg`, and some terminals never
  send one. The dark default has to be a complete, usable state.
- Re-render anything cached. A help footer rendered to a string in a constructor keeps its
  colours until it is rendered again.
- Some styles are copied at construction. A `list.Model` renders its pagination dots into
  `Paginator.ActiveDot` and `Paginator.InactiveDot` in `list.New`, so set those again from the
  new styles, and replace the item delegate with `SetDelegate`.
- Lip Gloss's `compat` package queries the terminal at import time with blocking I/O, outside
  the event loop, and exposes the answer as the variable `compat.HasDarkBackground`. Prefer
  the message.

## Bubbles

| v1 | v2 |
| --- | --- |
| `m.Width = w`, `m.Height = h` on help, table, textinput, viewport | `m.SetWidth(w)`, `m.SetHeight(h)`, read with `m.Width()`, `m.Height()` |
| `viewport.New(w, h)` | `viewport.New(viewport.WithWidth(w), viewport.WithHeight(h))` |
| `textinput.DefaultKeyMap` | `textinput.DefaultKeyMap()` |
| `input.PromptStyle`, `TextStyle`, `PlaceholderStyle` | `s := textinput.DefaultStyles(isDark)`, set `s.Focused.Prompt` and the rest, then `input.SetStyles(s)` |
| `input.Cursor.Style` | `s.Cursor.Color`, with `Shape` and `Blink` beside it |
| `list.NewDefaultItemStyles()`, `list.DefaultStyles()` | The same with `isDark` |
| `spinner.Tick` | `model.Tick` |

- A viewport scrolls horizontally by default, six columns a step, with `h`, `l` and the left
  and right arrow keys. `SetHorizontalStep(0)` keeps it vertical, as v1 was.
- A text input draws a virtual cursor by default. To use the terminal's cursor, turn the
  virtual one off with `SetVirtualCursor(false)`, take `input.Cursor()` in the root `View`,
  offset it by the input's position on screen and assign it to the view's `Cursor`.
- The default text input prompt is coloured with ANSI colour 7. v1 left it unstyled.

## Lip Gloss

- `lipgloss.Color("13")` is a function call that returns an `image/color.Color`. Declare
  colour variables and parameters with that type. `AdaptiveColor` is gone. Choose with
  `lipgloss.LightDark(isDark)(light, dark)`.
- `Width` and `Height` include the border. In v1 the border was added outside them, so a style
  with `Width(22)` and a right border filled 23 cells and now fills 22. Padding was always
  inside and margins are still outside. To keep a content width, add
  `style.GetHorizontalBorderSize()`.
- Under Bubble Tea, colours are downsampled for the terminal on output. A program that prints
  styled text itself uses `lipgloss.Println` and its siblings for the same result.

## Verifying

- `Update` and `View` can be tested without a terminal. Construct messages directly:
  `tea.WindowSizeMsg{Width: 80, Height: 24}`, `tea.KeyPressMsg{Code: 'q', Text: "q"}`,
  `tea.KeyPressMsg{Code: tea.KeyEnter}` and `tea.BackgroundColorMsg{Color: color.White}`. Read
  the root view's `Content` and its fields.
- Deliver the size and background messages in both orders, and before any data has loaded.
- Run the real binary in a terminal for key handling, mouse, resize and colour.
- A detached tmux session does not answer the background query on its own. Give the pane
  colours with `tmux select-pane -P 'bg=white,fg=black'` and tmux answers with them, which
  exercises the light path.
- The wheel can be sent as SGR mouse sequences, `\e[<65;10;10M` for down and `\e[<64;10;10M`
  for up, with `tmux send-keys -l`.
- When comparing styled output across versions, expect equivalent encodings to differ. v2
  writes a reset as `\x1b[m` where v1 wrote `\x1b[0m`.
