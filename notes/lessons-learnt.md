# DiscMail '99: lessons learnt

Godot 4.7, one-week jam, two colours, "Old Internet" theme. Each segment says **how it was done**, **what we used
from Godot** and **what to remember next time**. Older stage-by-stage notes are in [learning-notes.md](learning-notes.md).

## Contents

1. [Project structure and scenes](#1-project-structure-and-scenes)
2. [UI layout](#2-ui-layout)
3. [Theme: the two-colour look](#3-theme-the-two-colour-look)
4. [Signals: how parts talk](#4-signals-how-parts-talk)
5. [Game data](#5-game-data)
6. [Counters and labels](#6-counters-and-labels)
7. [Orders](#7-orders)
8. [Burner state machine](#8-burner-state-machine)
9. [Buffer meter](#9-buffer-meter)
10. [Day loop and shop](#10-day-loop-and-shop)
11. [Pausing](#11-pausing)
12. [Start screen and endings](#12-start-screen-and-endings)
13. [Loading screen](#13-loading-screen)
14. [Sounds and music](#14-sounds-and-music)
15. [Pop-up ads](#15-pop-up-ads)
16. [Day 1 tutorial](#16-day-1-tutorial)
17. [Feedback: flash and hints](#17-feedback-flash-and-hints)
18. [Web export and itch.io](#18-web-export-and-itchio)
19. [Testing and debugging](#19-testing-and-debugging)
20. [Checklist for the next game](#20-checklist-for-the-next-game)

---

## 1. Project structure and scenes

**How:** one main scene that holds the rules, plus two small reusable scenes.

| File | Job |
|---|---|
| `main.tscn` + `main.gd` | Screen layout, money, discs, days, shop, endings, tutorial |
| `burner_slot.tscn` + `.gd` | Burns one disc. Knows nothing about money |
| `order_card.tscn` + `.gd` | Shows one order and counts down its patience |

**Godot used:** scenes and instancing, `preload("res://order_card.tscn")`, `instantiate()`, `queue_free()`,
`@onready var x = %Name` (unique names).

**Remember:**
- If something appears more than once (cards, burners, enemies), make it its own scene.
- Set the **main scene** in Project Settings. Without it the export has nothing to run.
- `%Name` survives moving a node in the tree; a long `$A/B/C` path does not.

## 2. UI layout

**How:** no pixel positions for the main screen. Containers arrange everything: a top bar, then two columns
(orders, and collection with burner). Start, shop, loading and end screens are overlays stacked on top and toggled
with `visible`.

**Godot used:** `MarginContainer`, `VBoxContainer`, `HBoxContainer`, `GridContainer`, `PanelContainer`,
`CenterContainer`, anchors **Full Rect**, size flags **Expand/Fill**, `autowrap_mode`, window stretch mode
`canvas_items` at 1280×720.

**Bug we hit: the order column shrank.** Two "equal" columns are only equal while both contents fit. A container is
never narrower than its contents, and the one-line "Ready to Ship" label grew with every disc.
Fix: turn on **Autowrap (Word Smart)**.

**Remember:**
- Any label whose text grows at runtime needs autowrap (or clipping).
- Test layout with the **longest** content: all titles unlocked, full stock.
- `PanelContainer` stretches every child over each other. Put a `VBoxContainer` inside it.

## 3. Theme: the two-colour look

**How:** one theme file, `main_theme.tres`, set on the root `Control`. Every child inherits it. Changing red to
white was an edit in one file (plus the flash colour in code).

**Godot used:** `Theme`, `StyleBoxFlat` (background, border, padding), a **type variation** called `OverlayPanel`
for pop-up panels that need thicker borders and padding, `theme_type_variation`.

**Remember:**
- Put colours in the theme, not on single nodes.
- Disabled buttons use Godot's default grey unless you style the **disabled** state. That adds a third shade.

## 4. Signals: how parts talk

**How:** children report what happened; `main.gd` decides what to do. "Signal up, call down."

| Signal | Sent by | Main reacts by |
|---|---|---|
| `burn_requested(slot, is_fast)` | Burner | Checking discs, then `slot.start_burn(...)` |
| `burn_finished`, `burn_failed` | Burner | Adding stock, or flashing |
| `buffer_warning`, `stabilized` | Burner | Moving the tutorial on |
| `ship_clicked(card, item_id)` | Order card | Paying and removing the card |
| `order_expired` | Order card | Showing a message |

**Godot used:** `signal`, `.emit()`, `.connect()`, `.bind(value)` to say which button was pressed, lambdas
`func(): ...` for one-liners, `get_tree().node_added` to catch nodes created later.

**Remember:**
- A signal is **connected**, never called.
- Connect spawned things right after `instantiate()`.
- A button that does nothing usually has nobody connected.

## 5. Game data

**How:** all titles live in one `CATALOG` dictionary (title, type, price, unlock cost). The collection grid, orders
and shop are all built from it. Numbers that need tuning are constants at the top of `main.gd`.

**Godot used:** `const`, `Dictionary`, `Array[String]`, `.get(key, 0)`, `pick_random()`, `static var`.

**Remember:**
- Adding a title is one dictionary entry, with no new UI work.
- `static var` survives `reload_current_scene()`. We use it so a reboot skips the dial-up and tutorial.
- Name tuning values (`TARGET_MONEY`, `DAY_LENGTH_SEC`). Changing the target from 300 to 400 was one line.

## 6. Counters and labels

**How:** the number lives in a variable; a `refresh_*()` function writes it to the screen. Change the data first,
then refresh.

```gdscript
money += CATALOG[item_id]["sell_price"]
refresh_top_bar()      # "[$52 / $400]"
```

**Godot used:** `Label.text`, format strings (`"[Day: %d/%d]" % [day, MAX_DAYS]`), a `Timer` with a 1-second
`timeout` for the day clock, `_process(delta)` for smooth bars.

**Remember:**
- Never read a number back out of a label.
- `Timer` for whole-second events, `_process(delta)` for smooth motion.

## 7. Orders

**How:** a `Timer` fires every 4 seconds. If fewer than 3 cards are showing, main creates one for a random owned
title. Each card drains its own patience bar and frees itself at zero.

**Godot used:** `Timer` (`wait_time`, `autostart`), `instantiate()` → `add_child()` → `setup()` → `connect()`,
`_process(delta)`, `ProgressBar`, `set_process(false)`.

**Remember:** call `setup()` **after** `add_child()`, because `@onready` variables are empty until then.

## 8. Burner state machine

**How:** the burner is always in exactly one state.

```
IDLE ──start_burn──▶ BURNING ──time up──▶ IDLE (disc made)
                       │  ▲
              8x only  ▼  │ STABILIZE
                   BUFFER_WARNING ──2 s──▶ IDLE (disc ruined)
```

**Godot used:** `enum State { IDLE, BURNING, BUFFER_WARNING }`, `_process(delta)`, `randf_range` for when the
warning comes, button `disabled` and `visible`.

**Remember:**
- One `state` variable beats several true/false flags that can contradict each other.
- Write one reset function (`reset_to_idle`) and use it from every exit.
- Emit `burn_finished` **before** clearing the item id, or the value is gone.

## 9. Buffer meter

**How:** shows *why* only 8x needs STABILIZE. At 2x it stays at 100%. At 8x it drains to 20% and raises the
warning, then empties over 2 seconds. STABILIZE refills it.

**Godot used:** `ProgressBar.value`, `lerpf` to move between two values, `clampf`, `maxf`.

**Remember:** show a rule as something the player can **see**. A draining bar explains more than a paragraph.

## 10. Day loop and shop

**How:** 60 one-second ticks make a day. At zero the world pauses and the shop opens. "Start next day" clears the
cards, resets the burner and resumes. After day 5 the end screen appears. The shop is rebuilt from data every time
it opens or something is bought.

**Godot used:** `Timer.timeout`, `Button.new()` in code, `Callable` (each shop button passes only its own effect),
`disabled` for things you cannot afford.

**Remember:**
- Rebuild lists from data instead of patching single buttons.
- A locked item (2nd burner) can be shown disabled to hint at more.
- End the game early when the player can no longer recover (`check_bankrupt`).

## 11. Pausing

**How:** one function, `set_world_paused(paused)`, handles timers, moving nodes, pop-ups and music together.

**Godot used:** `Timer.paused`, `process_mode = PROCESS_MODE_DISABLED`, `AudioStreamPlayer.stream_paused`.

**Remember:** pausing timers alone is not enough. Anything with `_process` keeps running until you disable it.

## 12. Start screen and endings

**How:** overlays shown with `visible`. The start text states the goal, using the same constants as the game. One
`show_end_screen(won)` serves both win and loss. Win plays `new_win.mp3`; loss reuses the pop-up sound.
"Reboot" reloads the scene.

**Godot used:** `CenterContainer` + `PanelContainer`, `visible`, `get_tree().reload_current_scene()`.

**Remember:** tell the player the goal before the first click.

## 13. Loading screen

**How:** on the first CONNECT only, a fake modem loading bar runs exactly as long as the dial-up sound. The text
changes at 40% and 80%.

**Godot used:** `create_tween()`, `tween_method(func, 0.0, 100.0, seconds)`, `await tween.finished`,
`stream.get_length()`.

**Remember:** take the duration from the sound file, so swapping the sound keeps them in step.

## 14. Sounds and music

| Sound | When | How |
|---|---|---|
| Click | Every button, including ones made later | Hooked through `node_added` |
| Dial-up | First connect | Played with the loading bar, then stopped |
| CD burning | While burning | Restarted on `finished`, stopped on reset |
| Background music | During play only | `play(21.0)`, `loop_offset` 21 s, `stream_paused` |
| Pop-up | Ad appears, and on losing | Stopped when the ad closes |
| Win | Winning end screen | Played once |

**Godot used:** `AudioStreamPlayer`, `play(from_seconds)`, `stop()`, `stream_paused`, `loop`, `loop_offset`,
`finished`, `volume_db` (music at -14 so effects stay audible).

**Remember:**
- One player node per sound that may overlap.
- We cut long files into short clips (`cd_burning.wav`, `dialup.wav`) and excluded the sources from the export.
- Note where each sound came from and its licence. Pixabay needs no credit, but don't share the files on their
  own, and check the jam rules.

## 15. Pop-up ads

**How:** a `Timer` every 12 seconds shows a random message at a random position. An invisible full-screen shield
sits under the ad and takes every other click. The shop sells a blocker.

**Godot used:** `PanelContainer`, a plain `Control` as a click shield, `visibility_changed` (one handler for
shield and sound), `reset_size()`, `get_viewport_rect()`.

**Bug we hit:** players could click around the ad. A panel only blocks its own area.

**Remember:** for anything that must be answered first, block the whole screen.

## 16. Day 1 tutorial

**How:** a second state machine in `main.gd`. Seven on-screen steps: pick → burn 2x → ship → pick → burn 8x and
stabilise → ship → close a pop-up. Only the button being taught is enabled. The clock, orders, patience and random
ads wait until the end.

```gdscript
func set_lesson(next: Lesson) -> void:
    lesson = next              # 1. change the step
    # 2. then make hint, buttons and locks match it
```

**Godot used:** `enum`, a `Dictionary` of step → text, `disabled`, `set_process(false)`, two new signals from the
burner, a flag (`hold_warning`) so the first warning waits for the player.

**Remember:**
- Teach by doing, one new action per step, with no way to fail.
- Put all "what the screen looks like in this step" in one function.
- The tutorial reuses the real buttons and scenes, so it can't teach something the game doesn't do.

## 17. Feedback: flash and hints

**How:** a failed action flashes the background for 0.08 seconds and writes why. Hints show only during the
tutorial.

**Godot used:** `ColorRect.color`, `await get_tree().create_timer(0.08).timeout`.

**Remember:** save the normal colour once and restore that, so two quick flashes can't leave it stuck.

## 18. Web export and itch.io

**How:** a **Web** preset (threads off) exports to `build/web/index.html`. The contents of that folder are zipped
with `index.html` at the top level and uploaded as an HTML game.

**Godot used:** export templates, `export_presets.cfg`, `exclude_filter`, `build/.gdignore`.

**Remember:**
- Opening `index.html` by double-click does not work. Serve it:
  `python3 -m http.server 8000 --directory build/web`
- Re-export **and re-upload** after every change. The browser build does not update itself.
- Play the itch.io version yourself. That is where the column bug showed up.

## 19. Testing and debugging

**How:** run after each small step. For the tutorial, a script started the game, pressed the buttons and checked
the state; screenshots checked the layout.

**Godot used:** Output panel, `print`, `--headless`, `-s test_script.gd`, `--export-release`.

| Symptom | Cause | Fix |
|---|---|---|
| Error when spawning a card | Called a signal like a function | `.connect(...)` |
| Whole screen vanished | `queue_free()` on itself | `card.queue_free()` |
| Null node error | Name differs from the scene | Copy names, don't retype |
| Text rebuilt on every loop pass | Line indented inside `for` | Indentation is meaning |
| Column shrinks during play | Long one-line label | Autowrap |
| Clicks pass around the ad | Only the panel blocked | Full-screen shield |

## 20. Checklist for the next game

- [ ] Write the core loop in one line before building.
- [ ] One script owns each number.
- [ ] Separate scene for anything that repeats.
- [ ] Theme first, then screens.
- [ ] Export to web on day 1, not the last day.
- [ ] Plan the tutorial while designing the mechanics.
- [ ] Add sounds as you go and record their sources.
- [ ] Test with the longest text and the fullest inventory.
