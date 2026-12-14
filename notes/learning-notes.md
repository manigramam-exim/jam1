# DiscMail '99: my Godot notebook

> A scratchpad, not a course lesson. It is the "what I learned and why" from building the DiscMail '99 jam game
> (Godot 4.7, 2 colours, "Old Internet" theme). It follows the order of your questions, so you can look up the
> question you had and find the answer.
> Lesson 8.1 ([one source of truth](../../tools/knowledge/08-godot-hands-on/8.1-one-source-of-truth.md)) is the deeper version of the core idea.
> Notes marked **(opinion)** are my judgement, not Godot rules.

**Status when written:** stage 1 (burner) and stage 2 (orders and shipping) work. Stage 3 (day clock and shop)
code was written but **not confirmed running yet**. Stage 4 (2nd burner, pop-ups, win/lose, polish) is not started.

---

## 0. The one idea behind everything

```
        ┌──────────────────────────────┐
        │  main.gd  = the rules + data │   money, blank_discs, ready_discs,
        │  (the coordinator)           │   owned_ids, day, selected_item_id
        └──────▲───────────────┬───────┘
   signals UP   │               │  CALLS DOWN
 (what happened)│               ▼ (do this)
   ┌────────────┴──┐   ┌───────────────┐
   │ burner_slot   │   │  order_card   │   small scenes: each does ONE job,
   │ burn_finished │   │  ship_clicked │   knows nothing about money or the shop
   └───────────────┘   └───────────────┘
```

| Rule | In one sentence |
|---|---|
| **Single source of truth** | Every number lives in one place (`main.gd`). Labels only *show* it. |
| **Signal up, call down** | Children announce events; the parent decides and gives orders. |
| **Change data, then refresh the view** | Update the number, then redraw whatever shows it. |
| **Rebuild from data** | Don't patch a label. Rebuild it from the data each time. |

Why it matters: when a bug appears, you know where to look. A wrong number is a `main.gd` problem. A wrong
animation or bar is a scene problem.

---

## 1. Godot building blocks used, with why

| Feature | What it is | Why used here | Where else you'll use it |
|---|---|---|---|
| `@onready var x: Label = %Name` | Grab a node after the scene is built; `%` finds it by unique name | Scripts need handles on labels and buttons. `%` survives moving nodes around the tree. | Any script that touches UI or children |
| `signal` / `.emit()` / `.connect()` | A node shouts; others listen | Burner and order cards report events without knowing `main.gd` | Enemy dies → score; health changes → bar; button → menu |
| `enum State {IDLE, BURNING, BUFFER_WARNING}` | A named list of states | Burner is always in exactly one state. `if state == State.BURNING` reads like English. | Enemy AI, player (idle/run/jump), menus, tutorials |
| `_process(delta)` | Runs every frame; `delta` = seconds since last frame | Smooth bars and countdowns that run the same speed on any computer | Timers, movement, fades, cooldowns |
| `Timer` node | Counts down and emits `timeout` | Order spawns and the 1-second day clock | Spawn waves, buff durations, delays |
| `Dictionary` | Key → value lookup | `CATALOG` (title/price per id) and `ready_discs` (how many of each) | Inventories, stats, save data |
| `.get(key, 0)` | Dictionary read with a default | First disc of a title: key doesn't exist yet, so no error | Counting anything |
| `PackedScene.instantiate()` | Make a copy of a scene in code | Each order card is a copy of `order_card.tscn` | Enemies, bullets, pickups, popups |
| `queue_free()` | Remove a node safely at the end of the frame | Removing cards and rebuilding lists | Anything that despawns |
| `.bind(value)` / lambda `func():` | Add extra info to a signal / write a tiny function inline | Each collection button needs to know *which* title it is | Per-item buttons, tween callbacks |
| `Callable` | A function stored in a variable | `add_shop_button(label, cost, on_buy)`: each button passes only what differs | Menus where each entry does something different |
| `process_mode = DISABLED` | Stops a node and its children | Pausing the game while the shop is open | Pause menu, cutscene, dialogue |
| Containers (VBox/HBox/Grid/Margin/Panel/Center) | Auto-layout | UI that adapts to screen size, no pixel positions | Every UI |
| `PanelContainer` stretches all its children | It forces children to fill it | Why the burner's ProgressBar must sit inside a VBox | Layout debugging |

---

## 2. Your questions, and the insight behind each answer

### Q1. "Where do I start now?" / "What is the learning plan?"
**Insight:** a plan only helps if you know *which step you are on*. The plan became four stages, each ending in
something you can run: **1 burner → 2 orders and shipping → 3 day clock and shop → 4 polish**.
**Habit:** finish a stage, run it, *then* move on. Don't write stage 3 while stage 2 is untested.

### Q2. "Are these lessons purely based on the transcripts?" / "Teach core concepts, specific to our game"
**Insight:** a trick without a reason is a recipe, and a recipe breaks the moment your game differs. Every step in
these notes has a **why** and a **where else**. Use the "where else" column when you start a new game.

### Q3. "Order card works, but clicking SHIP does nothing, and clicking a title only prints"
**Insight:** a button that "does nothing" usually means **nobody is listening to it**. A signal with no connection
is silent, not broken. The `print` was a *stub*, a placeholder that proves the click arrives.
**Debug path:** click → is the signal emitted? → is it connected? → does the handler run? → does it change data?
→ does the view refresh?

### Q4. "Does our current build need to change based on this plan?"
**Insight:** compare your build to the plan *before* adding features, so layout problems don't pile up.
Checks that mattered: **Full Rect** on the background and margin, **Expand** flags so panels share width,
**Columns = 2** on the grid, and a **unique name** on the `OrderSpawnTimer`.

### Q5. "Tell me what needs to be done for the burner scene, why, and where else it's used"
**Insight:** the burner is a **reusable component**. It handles burning and nothing else. Because it knows
nothing about discs or money, a second burner is just a second instance of the same scene.
**Where else:** any "thing that exists several times": enemies, shop slots, inventory cells, turrets.

### Q6. "Burner script is done, does it look good?"
Bugs found, and the lesson behind each:

| Bug | Lesson |
|---|---|
| Node named `Stabilize8xBtn` in code, `StabilizeBtn` in scene | **Names are strings.** A typo isn't caught until runtime. Copy-paste names, don't retype. |
| `else duration` instead of `else 12.0`-style line | After a one-line `if/else` expression, read it aloud: "5 seconds if fast, otherwise 12". |
| `elif` indented one level too deep | **In GDScript indentation is meaning.** The `elif` must line up with its `if`. |
| `ORDER_CAR_SCENE` vs `ORDER_CARD_SCENE` | Same lesson as names. Use autocomplete (Ctrl+Space) instead of typing from memory. |
| Missing `return` after the finish block | After you finish something, `return`, or the rest of the function runs on stale state. |
| `"%s BURNING"` vs `"%s: BURNING"` | Cosmetic, but visible. Keep text consistent in one helper once strings repeat. |

### Q7. "I asked yesterday and you said this order means we need not create a variable"
**Insight:** **order of operations changes what you must remember.** Emitting `burn_finished(current_item_id)`
*before* `reset_to_idle()` clears `current_item_id` means the value is still there when you emit. Reverse the
order and you'd need a temporary variable. Both are valid; pick one on purpose.
**Rule:** when you clear state, ask "does anything still need the old value?"
**Trade-off:** emit-first means a listener sees the burner still in its old state. That matters only if a handler
reads `slot.state`. Nothing does yet.

### Q8. "Must anything be changed now, in precise terms, and why?"
**Insight:** separate three kinds of problem, in this order: **must fix** (breaks the game) → **should fix**
(fragile) → **cosmetic**. Don't mix them or you waste time polishing while a crash waits.
Also: "the script is correct" and "the game works" are different. The burner was correct but not placed in the
main scene yet, so nothing ran.

### Q9. "Explain why we do each step in main.gd, the Godot feature, and where else"
That became section 1 above. **Insight:** every handler follows the same shape:

```
1. guard      (is this allowed?  if not: message + return)
2. change data (money, discs, counts)
3. refresh views (labels, grids)
4. tell children what to do (call down)
```

### Q10. "Check the code. What errors are there?" (stage 2)
Three real mistakes, one lesson each:

| Mistake | What it did | Lesson |
|---|---|---|
| `card.ship_clicked(_on_ship_clicked)` | Tried to call a signal like a function → error on first spawn | A signal is **connected**, never called: `card.ship_clicked.connect(...)`. `emit` fires it. |
| `queue_free()` instead of `card.queue_free()` | Would delete the **whole main scene** (the script's own node) | In a script, a bare function call acts on **self**. Name the object you mean. |
| `ready_label.text = ...` indented inside the `for` loop | Rebuilt the text on every pass; wrong if the dictionary is empty | **Indent = scope.** Anything that should run once goes *after* the loop. |

### Q11. "Where is this?" (the indentation problem)
**Insight:** when you're told a bug is "in the loop", ask for the **file and line**. Tabs show as spaces in the
editor; Godot's `Shift+Tab` unindents a selected line. Turn on **Editor Settings → Text Editor → Appearance →
Draw Tabs/Whitespace** to see indentation errors.

---

## 3. The bug catalogue (look here first when something breaks)

| Symptom | Likely cause | Check |
|---|---|---|
| "Invalid call. Nonexistent function 'xyz'" on a signal name | Called the signal instead of `.connect(...)` | Is the name a `signal` in the other script? |
| Whole screen vanishes after one action | `queue_free()` without an object, so it freed `self` | Search for bare `queue_free()` |
| "Invalid access to property or key" / null | `@onready` name doesn't match the scene node, or `%` unique name is off | Compare spelling; is **Access as Unique Name** on? |
| A label shows the old value | Changed the data but forgot to refresh | Is there a `refresh_*()` call right after the change? |
| A button does nothing | Not connected, or connected to a function that returns early | Add a `print` at the top of the handler |
| Something happens twice per tick | Signal connected both in the editor *and* in code | Check the **Node → Signals** tab and your `_ready()` |
| Bars keep draining while the shop is open | Only `Timer`s paused; `_process` nodes still run | Use `process_mode = DISABLED` on those nodes |
| A node ignores its expected size | Parent isn't a container, or flags aren't set | Full Rect / Expand / minimum size |
| New spawned things don't react | Signals connected only in `_ready()`, but they spawn later | Connect at spawn time, right after `instantiate()` |
| Off-by-one text like "BURNING" vs "A: BURNING" | Hard-coded strings in several places | Put it in one helper |

---

## 4. Patterns to reuse in the next game

| Pattern | Recipe | DiscMail example |
|---|---|---|
| **Coordinator + components** | One script owns data and rules; scenes do one job and emit signals | `main.gd` + `burner_slot` + `order_card` |
| **State machine with enum** | `enum`, one `state` var, `match`/`if` on it | Burner: IDLE → BURNING → BUFFER_WARNING |
| **Countdown with delta** | `value -= delta`; at ≤ 0 emit and stop processing | Order patience |
| **Spawn then connect** | `instantiate()` → `add_child()` → `setup()` → `connect(...)` | Order cards |
| **Data-driven UI** | A dictionary describes items; code builds buttons from it | `CATALOG` → collection grid and shop |
| **Guard clauses** | Check bad cases first and `return` | `_on_burn_requested`, `_on_ship_clicked` |
| **Counting with a dictionary** | `d[k] = d.get(k, 0) + 1` | `ready_discs` |
| **Callable for variation** | One shared function; pass what differs as a `Callable` | `add_shop_button(label, cost, on_buy)` |
| **Pause by process mode** | `process_mode = DISABLED` on the parts that must freeze | Shop overlay |

---

## 5. Habits that save time

1. **Run after every small step.** F5 often; a new error is almost always in the last thing you typed.
2. **Read the Output panel first.** The error names the file and line. Open that line before guessing.
3. **Add a `print` to test a connection.** One line proves a signal arrives.
4. **Copy node names, don't retype them.**
5. **Before you write more code, finish the editor steps** (node placed, `%` on, signal connected).
6. **Fix in order:** must (crashes) → should (fragile) → cosmetic.
7. **Ask "who owns this number?"** If two scripts both change `money`, move one of them.
8. **One stage at a time.** Don't start stage 4 with stage 3 untested.

---

## 6. Open items (as of this note)

- [ ] Confirm stage 3 runs: day clock, shop, buying, next day, win at day 5.
- [ ] Check there is only **one** connection for `OrderSpawnTimer` and `DayTimer` (editor *or* code).
- [ ] Stage 4: 2nd burner (`BurnerSlot2`, connect both slots), pop-up ad and blocker, bankrupt check, end overlay,
      title screen, sound.
- [ ] Editor fix-now list: Full Rect on `Background`/`Margin`, `Columns = 2`, project name, clear colour.
- [ ] After the jam: write what *you* would do differently, and put it in this file.

## 7. Quick glossary

| Word | Meaning |
|---|---|
| **Node** | One building block in the scene tree (Label, Button, Timer…) |
| **Scene** | A saved tree of nodes you can reuse (`burner_slot.tscn`) |
| **Instance** | One copy of a scene placed in the game |
| **Signal** | A node's announcement that something happened |
| **Handler** | The function that runs when a signal arrives (`_on_ship_clicked`) |
| **Stub** | A placeholder function (just a `print`) that you fill in later |
| **State** | What something is *right now* (IDLE, BURNING) |
| **Delta** | Seconds since the last frame |
| **Guard clause** | An early `return` for the bad case |
| **Callable** | A function stored in a variable |
| **Lambda** | A small unnamed function written inline |
| **Unique name (`%`)** | A node you can find by name from anywhere in its scene |

## Sources

This notebook is working notes from building the game and from the jam guide
(`discmail99_complete_guide.md`, the user's own download) and our conversation. It does not cite the S/R
transcript register. For sourced claims on signals and autoloads, see
[8.1](../../tools/knowledge/08-godot-hands-on/8.1-one-source-of-truth.md) (S06, R6, R11).
