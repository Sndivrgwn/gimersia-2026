# Status Integrasi Audio

Dokumen ini merangkum seluruh pekerjaan integrasi audio yang **sudah selesai dikerjakan** beserta seluruh cue yang sudah terpasang mengikuti pola [AUDIO_GUIDE.md](AUDIO_GUIDE.md). Untuk 1 cue tersisa yang belum ada file-nya (`ui_splash_sting`), lihat [AUDIO_MISSING.md](AUDIO_MISSING.md).

---

## Ringkasan Progres

| Kategori | Total di Panduan | Sudah Terintegrasi | Belum Ada | Catatan |
| --- | :---: | :---: | :---: | --- |
| Musik & Sting (`music/`) | 7 | **7** | **0** | Semua track loop & sting lengkap (`music_menu`, `music_day`, `music_night_tension`, `music_rescue`, `music_victory`, `music_game_over`, `music_death_sting`) |
| Ambience (`ambience/`) | 5 (+2 layer pantai) | **5** (+2 layer) | **0** | Hutan, Pantai (`ocean + wind`), Malam, Sungai, transisi Fajar & Senja |
| SFX (`sfx/`) | 80 | **80** | **0** | Seluruh 80 cue SFX lengkap beserta varian `_1.._4` (termasuk 12 cue fauna, 7 loop, QTE api, campfire, gathering, raid, ship horn) |
| UI (`ui/`) | 12 | **11** | **1** | Semua UI `.ogg` lengkap beserta varian `_1.._2`; hanya `ui_splash_sting` yang belum ada |
| **Total Cue Panduan** | **104** | **103** *(+2 layer pantai)* | **1** | **99% selesai** — seluruh **12/12 Prioritas 1 (Wajib)** & **seluruh Prioritas 2 (Penting)** sudah aktif |

---

## Infrastruktur yang Sudah Dibangun

1. **Audio Bus Layout** — [default_bus_layout.tres](../../default_bus_layout.tres) (terdaftar di `project.godot`)
   - Bus: `Master` → `Music`, `SFX`, `Ambience`, `UI` (`UI` di-set `-3 dB`).
2. **Autoload `AudioManager`** — [audio_manager.gd](../../src/core/managers/audio_manager.gd)
   - Membaca kontrak dari [audio_registry.tres](../../src/data/audio/audio_registry.tres) dan memuat otomatis semua varian `res://assets/audio/<kategori>/<key>_1.._N.ogg` (prioritas varian sebelum file tunggal `<key>.ogg`).
   - Pool non-spasial (`16` player), pool spasial 2D (`16` `AudioStreamPlayer2D`), **managed loop players** (`craft_loop`, `build_loop`, `repair_loop`, `player_low_hp_loop`, `player_sprint_breath`, `player_protection_loop`), pemutar musik loop & sting.
   - **Global UI Hook:** semua `BaseButton` di seluruh scene otomatis terhubung ke `ui_click` & `ui_hover`.
   - **Ducking otomatis:**
     - Pause menu: `Music` `-6 dB`, `Ambience` `-4 dB`
     - Sting kematian / kemenangan: `Music` `-6 dB`
     - `raid_warning_horn`: `Ambience` `-6 dB` (2.5 s)
     - `music_victory`: `SFX` `-3 dB` (10 s)
   - **Ambience Zone Crossfade (~1.8 detik):**
     - **Hutan / Camp (Siang):** `ambience_day.ogg`
     - **Pantai Selatan & Timur (Siang):** layer `ambience_beach_ocean.ogg` + `ambience_beach_wind.ogg`
     - **Sungai (Siang):** `river_loop.ogg` + sedikit `ambience_day.ogg`
     - **Tebing Barat (Siang):** `ambience_beach_wind.ogg` + sedikit `ambience_day.ogg` & `ocean`
     - **Malam:** `ambience_night.ogg` (dengan sisa halus ombak/angin di pantai atau aliran sungai di sungai).
3. **Bridge Gameplay Pulau** — [island_audio_bridge.gd](../../src/core/managers/island_audio_bridge.gd) (dipasang di [island.gd](../../src/levels/island/island.gd))
   - Menghubungkan seluruh **103 cue aktif** ke sinyal gameplay, termasuk:
     - **Musik & Siklus Hari:** `music_day`, `music_night_tension`, `music_rescue`, `music_victory`, `music_game_over`, `music_death_sting`, `dawn_sting`, `night_start_sting`, `dawn_transition`, `dusk_transition`.
     - **Menu Utama:** `music_menu` diputar otomatis di [main_menu.gd](../../src/ui/menus/main_menu.gd).
     - **Player:** langkah kaki per zona (`sand`, `grass`, `water`, `wade`, `sneak`), `player_sprint_breath` loop, `player_low_hp_loop` (volume meningkat seiring HP turun), `player_protection_loop`, `player_hunger_warning`, `player_thirst_warning`, `player_attack_swing`, `player_hit_flesh`, `player_hurt`, `player_death`, `player_respawn`, `player_dodge`, `player_kill_confirm`, `player_eat`, `player_drink`, `player_bandage`, `player_use_item`, `player_swap_held`.
     - **Gathering & Inventory:** `gathering_chop_hit`, `gathering_tree_fall`, `gathering_mine_hit`, `gathering_rock_break`, `gathering_pick_berry`, `gathering_pick_fiber`, `gathering_pick_coconut`, `gathering_cut_bambu`, `item_pickup`, `loot_bag`.
     - **Crafting, Building & Camp:** `craft_loop`, `craft_done`, `cook_sizzle`, `build_loop`, `build_done`, `repair_loop`, `repair_done`, `base_place_confirm`, `base_place_invalid`, `fence_hit`, `fence_break`, `structure_destroyed`, `chest_open`, `chest_close`, `tent_sleep`, `night_watch_start`, `night_watch_stop`, `station_open`, `station_close`.
     - **Campfire & QTE Api:** `fire_flint_strike`, `fire_qte_good`, `fire_qte_perfect`, `fire_qte_miss`, `campfire_ignite`, `campfire_loop` (spasial), `campfire_ember_loop` (otomatis menggantikan loop utama saat fuel ≤ 60 s), `campfire_refuel`, `campfire_out`.
     - **Fauna (WildBoar & IslandDeer — 12 cue):** `boar_alert`, `boar_telegraph`, `boar_charge`, `boar_bite`, `boar_hurt`, `boar_death`, `boar_idle`, `deer_alert_snort`, `deer_startle`, `deer_flee_steps`, `deer_hurt`, `deer_death`.
     - **Profisiensi, Raid & Endgame:** `proficiency_level_up`, `proficiency_passive_unlocked`, `raid_warning_horn`, `flare_launch`, `beacon_activate`, `ship_horn`.
     - **UI (11 cue):** `ui_click`, `ui_hover`, `ui_pause_on`, `ui_pause_off`, `ui_panel_open`, `ui_panel_close`, `ui_error`, `ui_hint`, `ui_toast` (lewat `signal toast_shown` di [toast_hud.gd](../../src/ui/hud/toast/toast_hud.gd)), `ui_banner`, `ui_tab_switch` (lewat `TabContainer.tab_changed` di `BagPanel`).
4. **Audio Cutscene (Prolog, Ending & Game Over)** — [prologue_cutscene.gd](../../src/ui/menus/prologue_cutscene.gd)
   - Menghentikan musik menu / ambience pulau saat cutscene mulai, lalu memutar ambience & SFX per `FxPreset` slide:
     - **Prolog (`prologue_cutscene.tscn`):** `STORM` (`rain.ogg` + `wind.ogg` + `lightning.ogg`), `COCKPIT_ALARM` (`alarm.ogg` + badai), `DIVE_CRASH` (`wind.ogg` + `explosion-big.ogg` tepat saat flash benturan), `MORNING_SMOKE` (`ambience_beach_ocean.ogg` + `dawn_transition`).
     - **Ending (`ending_cutscene.tscn`):** `ENDING_FLARE` (`flare_launch`), `ENDING_SHIP` (`ship_horn` + ombak), `ENDING_SAIL_AWAY` (`music_victory` + ombak & angin), `ENDING_SUNRISE` (`dawn_transition` + ombak).
     - **Game Over (`gameover_cutscene.tscn`):** `GAMEOVER_CAMPFIRE` (`campfire_out` + `ambience_night`), `GAMEOVER_SHIP_PASS` (`ship_horn` pelan/jauh + ombak), `GAMEOVER_SILENT_ISLAND` (`music_game_over` + angin).
5. **Tes Otomatis** — [test_audio_manager.gd](../../tests/unit/test_audio_manager.gd) memverifikasi bus layout, kelengkapan 103/104 cue beserta varian `_1.._4`, managed loops, pergantian musik, crossfade hutan↔pantai, dan sinyal `PauseMenu`.

---

## Sisa Pekerjaan

Lihat [AUDIO_MISSING.md](AUDIO_MISSING.md) — saat ini hanya tersisa **1 cue opsional** (`ui_splash_sting`). Begitu `res://assets/audio/ui/ui_splash_sting.ogg` ditaruh, tinggal disambungkan ke `SplashScreen.entry_started`.
