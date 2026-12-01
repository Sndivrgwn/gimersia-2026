# AI Context — Gimersia 2026 (handoff)

> Entry point for an AI agent or a new developer. Read this first, then
> `FEATURE_MAP.md` for "where exactly do I change X". **Code is the source of
> truth** when a doc disagrees with it — and when that happens, fix the doc.
>
> Last verified: **2026-12-01**, static inspection of the repo at commit
> `e9deffd`. What was actually checked: `project.godot` (main scene, autoloads,
> Input Map), the scene flow in `splash_screen.gd` / `main_menu.gd` /
> `run_controller.gd` / `island.gd`, the module inventory under `src/`, the test
> inventory under `tests/`, and the audio asset count. What was **not** checked:
> a full green test run (the project runner has a hard 120 s timeout and the
> suite takes longer), manual playtest, and visual/audio feel.

---

## 1. What this project is

- Godot **4.7.2**, GDScript, renderer **GL Compatibility**, 60 FPS cap,
  stretch mode `canvas_items` / aspect `expand`.
- Top-down 2D survival. A plane-crash survivor builds a camp on an island and
  must survive **7 days** until a rescue ship arrives.
- MVP loop: `start → day → prepare → night → next day → day 7 → rescue (flare +
  Victory)`.
- Scope, roles and the original work list:
  `docs/noneditable/MVP_dan_Daftar_Pekerjaan_RTRw_Studio.docx.md`.
- Final gameplay numbers: `docs/noneditable/spesifikasi_teknis_mekanisme_gameplay_V8.md`
  ("the spec"). Where the code deliberately differs, see `SPEC_DELTAS.md`.

### 1.1 Scene flow (this changed; older docs say otherwise)

```text
project.godot run/main_scene
  res://src/ui/menus/splash_screen.tscn        # logo sequence + real load progress
    └─ next_scene_path (splash_config.tres)
       res://src/ui/menus/main_menu_animated.tscn
         ├─ "Mulai"      → res://src/ui/menus/prologue_cutscene.tscn (if enabled)
         │                  └─ res://scenes/main/main.tscn      ← the game
         ├─ "Lanjutkan"  → res://scenes/main/main.tscn (only if a save exists)
         ├─ "Kontrol" / "Kredit" / "Pengaturan" → in-menu overlays
         └─ "Keluar"
Game end:
  victory      → EndgameHUD plays res://src/ui/menus/ending_cutscene.tscn
  permanent death → GameOverScreen plays res://src/ui/menus/gameover_cutscene.tscn
  both offer  Mulai Baru (RunController) / Menu Utama
```

Facts that are easy to get wrong:

- The main scene is **`splash_screen.tscn`**, not `main_menu.tscn`.
- The menu used at runtime is **`main_menu_animated.tscn`** (script
  `src/ui/menus/main_menu.gd`, helper `main_menu_animator.gd`).
  `src/ui/menus/main_menu.tscn` still exists but is not the runtime entry.
- The game scene is **`scenes/main/main.tscn`**, not
  `src/levels/island/island.tscn`. `island.tscn` is a legacy minimum map kept
  for tests/debug; `main.tscn` is the AUTHORED world.
- `src/levels/island/island.gd` is the **root script of `main.tscn`**. That is
  where all HUD/manager wiring lives.

### 1.2 Autoloads (only these three)

| Autoload | Registered as | Purpose |
|---|---|---|
| `PhantomCameraManager` | UID in `project.godot` | Third-party camera manager (addon) |
| `DayNightManager` | `res://src/core/managers/day_night_manager.tscn` | The only game clock: day/phase, dusk, Night Watch, final dawn |
| `AudioManager` | `res://src/core/managers/audio_manager.gd` | Playback, buses, pools, music/sting, ambience crossfade, UI click/hover hook |

Not autoloads, but global-ish: `SettingsService` (node in the game scene, group
`settings_service`), `SaveService` (`RefCounted`, static API), `WeatherManager`
(node created at runtime by `island.gd`, group `weather_manager`),
`DailyRunStats` (node in the game scene, group `daily_run_stats`),
`CampAnchor`, `FreezeController`, `RaidDirector`, `NightSpawner`, `FaunaQuota`
(nodes in the game scene).

Still **absent**: `EventBus`, `GameManager`. Do not design around them.

### 1.3 What `scenes/main/main.tscn` contains

```text
Main (island.gd)                       ← all wiring in _ready()
├── World (AuthoredWorld, world_name="main_world", layout_seed=20260101)
│   ├── Visual/  Water · BeachSand · Grass · CliffStone · DirtPath (TileMapLayer)
│   ├── Zones/   ZoneArea polygons (Camp, Forest, beaches, cliffs, fords, mounds)
│   ├── Markers/ PlayerStart · PlaneWreckage · EmergencySuitcase · SignalBeacon
│   │            NightSpawns (16 Marker2D)
│   └── Resources/ ResourceArea + ResourceSpawnEntry
├── Player (group "player") + Inventory · Needs · Stats · Combat · Interactor ·
│         Crafting · Repair · Proficiency · StatusEffects · HealthRegen ·
│         BasePlacement · FireStarter · HotbarSelection · HeldItemVisual ·
│         PlayerLight · TargetIndicator · RiverDrinkZone · MotionTell · Wading
├── CampController (4 BlueprintSlot children) · FenceRing · CampAnchor
├── FaunaQuota · NightSpawner · RaidDirector · FreezeController · DeathController
├── EndgameController · Beacon (SignalBeacon) · RunController · DailyRunStats
├── DayNightVisual · WeatherOverlay · AmbientLife · CameraFeel · LowHpVignette
└── HUD/panels: Time · Needs · Stats · Hotbar · Interaction · Night · Endgame ·
    Toast · DamageNumbers · HitDirection · Hints · Goals · DawnRecap · Compass ·
    FireStarter · StatusEffect · PlaceholderLabels · BagPanel · ChestPanel ·
    StationPanel · PauseMenu · DeathScreen · GameOverScreen
```

`GatherDebug` (F2–F5, off by default) exists on `island.tscn` only.

---

## 2. Read order and which docs to share

For an AI session, the minimum useful set is:

1. **this file** (state, flow, rules, commands),
2. **`FEATURE_MAP.md`** (feature → files → tests → change recipe),
3. the specific spec section you are implementing (numbers live there),
4. `SPEC_DELTAS.md` when touching gameplay numbers/behaviour.

Full guide to handing this repo to an AI, including prompt templates:
**`AI_HANDOFF.md`**.

Other editable docs:

| Doc | What it is | When to open |
|---|---|---|
| `architecture.md` | Structure, dependency direction, module ownership | Adding a new module or crossing domains |
| `PANDUAN_MODUL.md` | How to use each implemented module + Input Map table | Wiring an existing module |
| `MVP_CHECKLIST.md` | Checkable status, per-phase history | Deciding what is left |
| `CONFIG_GUIDE.md` | **Generated**: every `.tres`, its owner and fields | Tuning any number |
| `ASSET_GUIDE.md` | **Generated**: asset slots, item icons, held items | Replacing art |
| `AUDIO_GUIDE.md` | **Generated**: every audio cue, bus, hook | Adding/changing sound |
| `WORLD_BUILDING_GUIDE.md` | **Generated**: building an AUTHORED world | Editing the map |
| `PANDUAN_INPUT.md` | **Generated**: every Input Map action and its purpose | Adding a key |
| `AUDIO_STATUS.md` / `AUDIO_MISSING.md` | Hand-written audio integration status | Audio work |

`docs/noneditable/` is **input only**: never edit those two files.

---

## 3. Commands (verified paths on this machine)

`GODOT` = `D:\Programming\Gamedev\Godot_v4.7.2-stable_win64_console.exe`
(also available: `Godot_v4.7.2-stable_win64.exe`).

```bash
# All tests (unit + integration) through the project runner.
# The runner kills the process after 120 s, so a cold full run reports TIMEOUT.
powershell -ExecutionPolicy Bypass -File tools/run_tests.ps1
TIMEOUT=600 bash tools/run_tests.sh        # bash twin, longer timeout

# Direct GUT, no wrapper timeout (best for the full suite)
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd \
  -gdir=res://tests/unit -gdir=res://tests/integration -gexit -glog=1

# One file / one test
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/unit/test_campfire.gd -gexit

# Boot checks (expect exit 0; 3000 frames lets threaded preloads finish)
"$GODOT" --headless --path . --quit-after 3000 res://scenes/main/main.tscn
"$GODOT" --headless --path . --quit-after 3000 res://src/ui/menus/main_menu_animated.tscn
"$GODOT" --headless --path . --quit-after 3000 res://src/ui/menus/splash_screen.tscn

# Regenerate docs (never hand-edit generated blocks)
"$GODOT" --headless --path . -s tools/generate_guides.gd
"$GODOT" --headless --path . -s tools/generate_input_guide.gd

# Asset audit / world validation
"$GODOT" --headless --path . -s tools/check_assets.gd
"$GODOT" --headless --path . -s tools/validate_world.gd
```

In-game debug keys: see `PANDUAN_INPUT.md` (F-keys, O for the world overlay,
K for the physics trace, Backtick to reload art, Home to show asset slots).

### Full suite result (measured 2026-12-01)

Command (direct GUT, no wrapper timeout):

```bash
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd \
  -gdir=res://tests/unit -gdir=res://tests/integration -gexit -glog=1
```

| Metric | Result |
|---|---:|
| Scripts | **134** (123 unit + 11 integration test scripts; `island_harness.gd` is a helper) |
| Tests | **1062** |
| Passing | **1006** |
| Failing | **55**, spread over **27** scripts |
| Risky/Pending | 1 (`slow_guard`; run with `GIMERSIA_SLOW=1`) |
| Asserts | **6407 / 6539** |
| Wall time | **155.49 s** |
| Exit code | **1** |

**The suite is NOT green.** The 55 failures are test-vs-design drift from later
gameplay/UI work, not from documentation changes. Clusters, so the next agent
knows what it is walking into:

- **Item stack size**: tests assert `max_stack = 20`; resources are now **99**
  and other definitions **25** (`test_item_definitions`, `test_inventory_component`,
  `test_chest_component`, `test_item_slot_store`, `test_bag_panel`).
- **Bag/tool UI redesign**: tabs are now `Tas / Rakit / Stat / Mahir` with hotkey
  numbers, tools use their own slots, slot text is `x 3` not `x3`; tests still
  assert the old labels/structure (`test_bag_panel`, `test_bag_proficiency`,
  `test_tool_slots`, integration `test_mission10_stations`).
- **Boar damage reduced**: bite **12 → 5** (`test_wild_boar`,
  `test_chase_coordinator`).
- **World content**: 48 night markers instead of 16 (`test_world_golden`,
  `test_island_wiring`); night-1 cap now 3 instead of 2 (`test_night_spawner`).
- **Needs drain retuned** (tent-sleep hunger assertion, `test_tent`).
- **End/pause screens copy & structure** changed (`test_fase5_summary`,
  `test_game_over_screen`, `test_pause_menu`).
- HUD/interaction assertions with engine errors (`test_interaction`,
  `test_fire_starter`, `test_feedback_hud`).

Do not report the suite as passing, and do not "fix" these by weakening tests
without deciding which side is correct. Old figures in history (836/836,
393/393) are obsolete.

---

## 4. Key contracts

### 4.1 DayNightManager — the only clock

Signals:

```gdscript
started
day_started(day: int)
night_started(day: int)
day_changed(day: int)
phase_changed(phase: int)              # ONE argument — do not add day
time_updated(day: int, phase: int, remaining_seconds: float)
hour_changed(hour: int)                # presentation clock (GameClockFormat)
dusk_started(day: int)
night_ended(day: int)
time_scale_changed(scale: float)
night_watch_changed(active: bool)
time_skipped(seconds: float)
rescue_started
```

Read API: `get_current_day()`, `get_max_days()`, `get_phase()`, `is_day()`,
`is_night()`, `get_phase_name()`, `get_phase_duration()`, `get_phase_elapsed()`,
`get_phase_progress()`, `get_remaining_seconds()`, `get_remaining_text()`,
`get_total_elapsed_seconds()`, `get_day_duration()`, `get_night_duration()`,
`get_day_ratio()`, `get_time_scale()`, `is_night_watch_active()`, `get_config()`,
`get_clock_hour()`, `get_clock_text()`, `get_clock_period()`.

Control: `start()`, `advance(delta)`, `skip_time(seconds)`,
`set_night_watch(active)`, `set_time_scale(value)` (`-1` = back to config,
`0` = frozen), `restart()`, `restore_state(day, phase, elapsed, rescue)`.

Rule: survival systems read `get_time_scale()` or listen to `time_skipped`.
Never keep a second timer, never count raw `delta` for game time.

### 4.2 StatsComponent (child of Player)

- Owns HP and the four proficiency **levels** (`strength_level`,
  `speed_level`, `mastery_level`, `agility_level`) plus their per-level effects.
- `add_modifier(source_id, stat, Kind.FLAT|PERCENT, value)`,
  `remove_modifier(source_id)`, stable namespaced ids (`&"lapar"`, `&"equip_armor"`).
- Stats: `max_hp`, `damage_reduction`, `move_speed`, `sprint_speed`,
  `attack_damage`, `attack_speed`, `dodge`, `craft_time`, `gather_time`,
  `sprint_fatigue_drain`.
- Getters: `get_max_hp()`, `get_move_speed()`, `get_sprint_speed()`,
  `get_attack_damage()`, `get_attack_cooldown()`, `get_dodge_chance()`,
  `get_damage_reduction()`, `get_craft_time_factor()`, `get_gather_time_factor()`,
  `calc_incoming_damage(raw)`. Never write base stats from outside.

### 4.3 NeedsComponent

- Hunger / Thirst / Fatigue 0..100 plus a Fatigue **cap**.
- `get_value()`, `set_value()`, `add()`, `spend_fatigue()`, `get_tier()`,
  `get_fatigue_cap()`, `restore_fatigue_capacity()`,
  `set_idle_regen_override(source_id, per_second)`, `tick(delta)`.
- Signals `value_changed(need, value)`, `tier_changed(need, tier)`,
  `fatigue_cap_changed(cap)`.
- `ItemEffect.fatigue` is **not** a plain delta: it raises the cap and fills the
  value by the same amount (historical field name).

### 4.4 InventoryComponent

- 12 bag slots (0-4 = hotbar) of `ItemStack`, plus WEAPON/ARMOR equipment and
  TOOL ownership. `add_item() -> int` leftover, atomic `remove_item()`,
  `move_slot()`, `use_slot()`, `add_or_drop()`, `equip()/unequip()/has_tool()`.
- Signals `slot_changed(index)`, `equipment_changed(slot)`,
  `inventory_changed()`, `add_blocked(item, remaining)`.
- Items are `ItemDefinition` `.tres` in `src/data/items/`, reached through
  `ItemCatalog.ALL` / `get_by_id()`.

### 4.5 Interaction (hold E)

- `Interactable` (group `interactable`) implements `get_prompt()`,
  `get_hold_time()`, `can_interact()`, `get_block_reason()`, `interact()`.
- `InteractorComponent` scans every 0.1 s, range from
  `interaction_config.tres`, resets on release/lost target/out of range.
- Repair uses hold **R** (`RepairComponent`), not the E framework.

### 4.6 World sources

- `WorldRules` is the facade every gameplay system uses (`zone_at`,
  `is_walkable`, `is_buildable`, `bounds`, `poi`, `night_spawn_points`,
  `resource_plan`, …).
- `FormulaWorld` = old formula island; `AuthoredWorld` + `ZoneGrid` =
  polygon/tilemap island. `WorldConfig.mode` selects; failure falls back to
  FORMULA. The production scene uses `AuthoredWorld` directly.
- `WorldValidator` codes W001-W017, overlay key **O**.

### 4.7 Services added after the spec

- **AudioManager**: `play`, `play_at`, `play_ui`, `play_throttled`,
  `start_loop`/`stop_loop`, `play_music`, `play_sting`, `duck_*`,
  `set_ambience_state(zone, is_night)`, `create_spatial_loop`. Missing `.ogg`
  = silent no-op, safe in headless tests. Buses: `Master → Music, SFX,
  Ambience, UI` (`default_bus_layout.tres`).
- **WeatherManager**: `Weather {CLEAR, RAIN, FOG, STORM}`, weighted roll on
  day/night change plus a 3-minute periodic roll, pity rule; multipliers
  `get_campfire_drain_multiplier()`, `get_fatigue_drain_multiplier()`,
  `get_hunger_drain_multiplier()`; `weather_changed(weather, name, description)`.
- **SaveService** (static): `has_save()`, `read_summary()`,
  `request_load_on_next_island()`, `consume_pending_load()`, `save_island()`,
  `load_island()`, `clear_save()`, `SAVE_PATH = user://save_run.json`,
  `FORMAT_VERSION = 1`. Autosaves on `day_started`, on quit and on
  pause → main menu; cleared on victory. **Partial save** — see §7.
- **SettingsService**: `juice_intensity`, `screenshake_enabled`, `hints_enabled`,
  `fullscreen`; `user://settings.cfg`.

---

## 5. Architecture rules

- **Domain-driven, feature-packaged composition.** Prefer composition.
- `src/core/` global managers/autoloads · `src/components/<x>/` reusable
  scene-agnostic components · `src/entities/<x>/` self-contained scene+script ·
  `src/levels/` maps, camp, world layer · `src/data/resources/` definitions,
  `src/data/configs/` tuning · `src/ui/hud/<x>/` read-only HUD,
  `src/ui/panels/` interactive panels, `src/ui/menus/` screens and cutscenes ·
  `src/utils/` static helpers · `tests/unit/` mirrors domains.
- Identifiers **English**; Indonesian UI strings and comments are normal.
- Static typing everywhere; `snake_case` files/vars, `PascalCase` classes,
  `SCREAMING_SNAKE_CASE` constants.
- **All tuning numbers live in `.tres`**, not constants. Check the owner in
  `CONFIG_GUIDE.md` before editing — generators overwrite their files.
- Gameplay reads Input **actions** in `_process`/`tick`; only UI panels use
  `_unhandled_input` for toggle/close.
- HUD is read-only: it listens to signals, it never owns gameplay state.
- Prefer additive signals/getters over changing existing signatures.
- One `CanvasModulate` for world tint; the sun sweep is a separate overlay.
- No `class_name` that clashes with an autoload name (`DayNightManager` has none).
- Scenes load at runtime; do not hardcode spec numbers in scene scripts.

---

## 6. How to add or fix a feature (checklist)

1. Find the feature in `FEATURE_MAP.md` → open its primary file and test file.
2. Read the test first. It documents the current contract better than prose.
3. Change the **smallest** unit: component → entity → wiring in `island.gd`.
4. If the number is tunable, put it in the owning `.tres` and in that
   generator (see `CONFIG_GUIDE.md` → "Peta pemilik file"), then regenerate.
5. If you add an item / recipe / input action / audio cue, also register it:
   - item → `src/data/items/<id>.tres` + `ItemCatalog.ALL`
   - recipe → `src/data/recipes/<id>.tres` + `CraftingComponent.RECIPE_FILES`
   - action → `project.godot [input]` or `InputSetup.ensure_actions()` +
     `InputGuideGenerator.PURPOSES`, then regenerate `PANDUAN_INPUT.md`
   - audio → `AudioRegistry` cue + `assets/audio/<category>/<key>[_N].ogg`
6. Add/extend a GUT test in `tests/unit/` (mirror the domain name).
7. Run that test file, then the affected suite. Never claim a full-suite pass
   you did not run.
8. Update `FEATURE_MAP.md` if you added a system, and `MVP_CHECKLIST.md` if you
   completed a checklist item. Update `SPEC_DELTAS.md` if you deviate from V8.
9. Regenerate docs if you touched data the generators read.

**Wiring rule:** anything that needs the player, HUD or another node is wired
in `src/levels/island/island.gd` (`_wire_hud`, `_wire_feedback_hud`,
`_wire_chest_panel`, `_wire_station_panel`, `_wire_pause_menu`,
`_wire_hud_visibility`, `_wire_audio`, `_wire_weather`, `_wire_save_hooks`,
`_wire_endgame`). Do not add cross-scene `get_node("/root/...")` calls from
leaf components.

---

## 7. Known gaps, risks and stale bits

Verified from code on 2026-12-01:

1. **Save is partial.** `SaveService.capture_island()` stores clock, player
   position, stats/HP, needs, proficiency, respawn tokens, inventory/equipment,
   camp anchor + built structures (HP, campfire fuel/lit). It does **not** store
   chest contents, fence segments, loot bags, ground pickups, fauna/raid state,
   weather, daily-goal progress, hint/opening state, or the campfire ignition
   history beyond `has_been_lit`. Adding a field means updating
   `capture_island` + `apply_to_island` + bumping `FORMAT_VERSION`.
2. **SaveService reaches into private fields** (`needs.set("_fatigue_cap", …)`,
   `prof.set("_xp", …)`, `prof.set("_max_reached", …)`). Fragile: renaming
   those fields silently breaks loading. Prefer adding public setters.
3. **One audio cue is missing**: `ui_splash_sting` (`AUDIO_MISSING.md`).
4. **`ASSET_GUIDE` "Dipakai di" metadata is partly stale**: the ground and
   wreckage slots still say `src/levels/island/island.tscn` because
   `asset_registry.tres` carries that string. Update the registry's `used_by`
   and regenerate if you care. (The generator's splash section was corrected
   and regenerated on 2026-12-01.)
5. **Older sections may still say `island.tscn`**: `PANDUAN_MODUL.md` keeps a
   few "scene dunia" references for history, and its header maps them to
   `scenes/main/main.tscn`. Integration tests genuinely still run against
   `src/levels/island/island.tscn`. Entry scenes were corrected on 2026-12-01;
   if you find a new contradiction, `AI_CONTEXT` §1.1 and `project.godot` win.
6. **The full suite is not green.** Measured 2026-12-01: 1006/1062 passing,
   55 failing in 27 scripts, 1 pending (see §3 for the clusters). The project
   runner's 120 s timeout cannot finish it; run direct GUT with a long timeout.
7. **No export/build verified.** No Windows export preset has been validated.
8. **No `EventBus`/`GameManager`.** Direct signals and group lookups are the
   pattern.
9. `phase_changed` still carries **only** `phase: int`.
10. **Legacy scenes remain**: `src/levels/island/island.tscn`,
    `src/ui/menus/main_menu.tscn`, `scenes/practice/practice1.tscn`,
    `src/levels/worlds/sample_island`. Do not "fix" them unless the task is
    about those scenes; `main.tscn` is the shipping world.
11. **Balance numbers have moved far from spec V8.** Examples from the live
    `.tres` (1 Dec 2026): hunger drain 0.75 day / 0.85 night, thirst 0.65 / 0.75,
    boar bite 5, day caps 5 boar / 10 deer, 48 night spawn markers.
    `CONFIG_GUIDE.md` is generated from the live resources, so for exact values
    trust it (and the `.tres`) over the spec and over `SPEC_DELTAS.md`.

---

## 8. Definition of done (MVP gate)

All true in one playable session:

1. Start the game from splash and control the character on the island.
2. Gather resources and return to camp.
3. Clock shows days and day/night ratios correctly (and the real-time clock).
4. Hunger, thirst, fatigue are visible and functional.
5. Wild animals threaten the player and can be fought.
6. Player survives the night.
7. Death shows Respawn / Main Menu.
8. Respawn returns to camp, drops items, applies limited debuffs.
9. Player reaches day 7 and triggers rescue (flare at the beacon → Victory).
10. Build is playable with no blocker bugs.

Acceptance detail: `MVP_CHECKLIST.md` §15 and the phase sections at the end.

---

## 9. Doc upkeep

- Editable: everything in `docs/editable/`. Non-editable input:
  `docs/noneditable/`.
- Generated files (never hand-edit inside the markers):
  `ASSET_GUIDE.md`, `CONFIG_GUIDE.md`, `AUDIO_GUIDE.md`,
  `WORLD_BUILDING_GUIDE.md`, `PANDUAN_INPUT.md`.
  `tests/unit/test_docs_in_sync.gd` fails when they drift.
- When you change code, update the matching row in `FEATURE_MAP.md`. That file
  is the index an AI uses to find your change next time.
