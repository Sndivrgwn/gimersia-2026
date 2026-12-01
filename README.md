# gimersia-2026

A Godot 4 game project: top-down 2D island survival, configured with a modular,
scalable architecture.

## ▶️ Run

Open the project in **Godot 4.7.2** and press Play, or run headless:

```bash
GODOT --headless --path . --quit-after 3000 res://scenes/main/main.tscn
```

Scene flow (see `docs/editable/AI_CONTEXT.md` §1.1):

```text
splash_screen.tscn → main_menu_animated.tscn → prologue_cutscene.tscn
                  → scenes/main/main.tscn  (the game)
Victory → ending_cutscene.tscn · Permanent death → gameover_cutscene.tscn
```

## 📁 Project Structure

```text
gimersia-2026/
├── assets/                       # Raw and processed external assets
│   ├── audio/                    # Music, SFX, ambience, UI (.ogg)
│   ├── characters/               # SpriteFrames .tres per karakter
│   ├── props/                    # SpriteFrames .tres per prop/dunia
│   ├── fonts/                    # Font files (.ttf, .otf, .tres)
│   ├── models/                   # 3D meshes, materials, and rigs
│   ├── shaders/                  # Custom shader files (.gdshader)
│   └── textures/                 # 2D art, sprites, tilesets, VFX, UI
├── scenes/
│   ├── main/                     # main.tscn — the shipping game scene
│   └── practice/                 # Legacy practice sandbox
├── src/
│   ├── core/                     # Autoloads, managers, clock, assets, doc generators
│   ├── data/                     # Resources (.tres), configs, items, recipes
│   ├── components/               # Reusable, scene-agnostic components
│   ├── entities/                 # Self-contained game objects (player, fauna, camp, props)
│   ├── levels/                   # Island, camp, and world sources
│   ├── ui/                       # HUD, panels, menus, cutscenes, fx
│   └── utils/                    # Reusable helper scripts
├── tests/                        # GUT unit + integration tests
├── tools/                        # Generators, test runners, validators
└── docs/                         # Design docs (editable) + spec inputs (noneditable)
```

## 📚 Documentation

Start here when you (or an AI) pick the project up:

- [AI context / handoff](docs/editable/AI_CONTEXT.md) — current state, scene flow, contracts, commands, known gaps.
- [Feature map](docs/editable/FEATURE_MAP.md) — feature → files → tests → how to change it.
- [How to hand this to an AI](docs/editable/AI_HANDOFF.md) — which docs to share, and why.
- [Spec deltas](docs/editable/SPEC_DELTAS.md) — where the code intentionally differs from the spec.

Reference:

- [Architecture & conventions](docs/editable/architecture.md)
- [Module usage guide](docs/editable/PANDUAN_MODUL.md)
- [MVP checklist](docs/editable/MVP_CHECKLIST.md)
- [Gameplay specification](docs/noneditable/spesifikasi_teknis_mekanisme_gameplay_V8.md) *(input only)*
- [MVP scope & division work list](docs/noneditable/MVP_dan_Daftar_Pekerjaan_RTRw_Studio.docx.md) *(input only)*

## Panduan

- [Asset & SpriteFrames guide](docs/editable/ASSET_GUIDE.md) — cara menaruh art (slot, nama file, fallback, `.tres`).
- [Config guide](docs/editable/CONFIG_GUIDE.md) — semua Resource `.tres` dan efek tuning-nya.
- [World building guide](docs/editable/WORLD_BUILDING_GUIDE.md) — dua mode dunia (FORMULA/AUTHORED), 12 langkah membuat pulau, validator W001-W017, overlay O.
- [Audio guide](docs/editable/AUDIO_GUIDE.md) — daftar cue audio, spesifikasi file, bus, dan hook; status di [AUDIO_STATUS.md](docs/editable/AUDIO_STATUS.md).
- `docs/editable/PANDUAN_MODUL.md` — wiring modul, Input Map, sistem aset.
- `docs/editable/PANDUAN_INPUT.md` — arti setiap tombol (Tab, I, P, F1-F12, J, Esc, ...), dibuat dari Input Map yang hidup.

## Tes

```bash
powershell -ExecutionPolicy Bypass -File tools/run_tests.ps1   # 120 s timeout
TIMEOUT=600 bash tools/run_tests.sh                            # timeout lebih panjang
```

Dokumen generated (`ASSET_GUIDE`, `CONFIG_GUIDE`, `AUDIO_GUIDE`,
`WORLD_BUILDING_GUIDE`, `PANDUAN_INPUT`) ditulis oleh `tools/generate_guides.gd`
dan `tools/generate_input_guide.gd`; jangan diedit tangan.
