# Feature Map — di mana memperbaiki / menambah apa

Peta ini menjawab: **"fitur X ada di file mana, tesnya apa, dan kalau saya mau
mengubahnya, mulai dari mana?"** Selalu dipakai bersama `AI_CONTEXT.md`.

Aturan baca:

- **Primary code** = tempat perilaku inti berada. Mulai dari sini.
- **Data/config** = angka dan definisi. Kalau yang diminta adalah tuning, ubah
  di sini, bukan di kode. Cek pemilik generator di `CONFIG_GUIDE.md`.
- **Tests** = kontrak yang sudah ada. Baca sebelum mengubah.
- **To change** = langkah pertama yang benar.

Path relatif terhadap root repo.

---

## 1. Boot, menu, dan cutscene

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Splash / loading layar pertama | `src/ui/menus/splash_screen.gd`, `splash_sequencer.gd`, `iris_overlay.gd` | `src/data/configs/ui/splash_config.tres` | `test_splash_screen.gd`, `test_splash_sequencer.gd` | Ubah urutan logo/durasi/skip di `.tres`; scene tujuan ada di `next_scene_path` |
| Menu utama (Mulai/Lanjutkan/Kontrol/Kredit/Keluar) | `src/ui/menus/main_menu.gd`, `main_menu_animator.gd`, `menu_kit.gd` | `main_menu_animated.tscn` | `test_pause_menu.gd`, `test_iris_transition.gd` | Tombol baru: `main_menu.gd` + `menu_kit.gd`; jangan ubah `project.godot` |
| Transisi iris / loading / fade | `src/ui/menus/iris_transition.gd`, `src/ui/fx/enter_transition.gd`, `loading_transition.gd`, `screen_fade.gd` | — | `test_iris_transition.gd` | Semua transisi scene lewat helper ini; jangan bikin tween baru di scene |
| Prolog | `src/ui/menus/prologue_cutscene.gd`, `prologue_sequencer.gd`, `prologue_stage_fx.gd` | `src/data/configs/ui/prologue_config.tres` + `PrologueSlide`; `next_scene_path` default = `scenes/main/main.tscn` | `test_prologue_cutscene.gd` | Slide/teks/audio per slide di `.tres`; `FxPreset` di `prologue_cutscene.gd` |
| Ending (Victory) | `src/ui/hud/endgame/endgame_hud.gd` → `src/ui/menus/ending_cutscene.tscn` | `src/data/configs/ui/ending_config.tres` | `test_endgame_controller.gd` | Panel victory & cutscene dipanggil dari `EndgameHUD._on_victory()` |
| Game Over | `src/ui/menus/game_over_screen.gd` → `gameover_cutscene.tscn` | `src/data/configs/ui/gameover_config.tres` | `test_game_over_screen.gd` | Sama: layar akhir + cutscene, lalu tombol Mulai Baru / Menu Utama |
| Layar akhir dasar (blokir pause, guard input) | `src/ui/menus/end_screen.gd` | — | `test_game_over_screen.gd` | Base class untuk DeathScreen/GameOverScreen |
| Menu jeda / pengaturan / bantuan | `src/ui/menus/pause_menu.gd`, `settings_panel.gd`, `help_panel.gd`, `src/ui/ui_back_stack.gd` | `SettingsService` (`user://settings.cfg`) | `test_pause_menu.gd` | Esc berlapis lewat `UiBackStack.close_top()`; setelan baru di `settings_service.gd` |
| Skin/tema UI | `src/ui/ui_skin.gd`, `src/ui/panels/inventory/ui_skin.gd` | `asset_registry` slot `ui_*` | `test_ui_skin.gd` | Tanpa art, fallback tema tetap jalan |

---

## 2. Scene permainan & wiring

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Scene permainan | `scenes/main/main.tscn` | `World` = `AuthoredWorld` (`main_world`) | `tests/integration/island_harness.gd` | Node baru → wiring di `island.gd` |
| Semua wiring lintas node | `src/levels/island/island.gd` (`_wire_*`) | — | `test_island_wiring.gd` | Tambah `_wire_x()` dan panggil dari `_ready()` |
| Peta minimum legacy | `src/levels/island/island.tscn`, `island_builder.gd`, `island_zones.gd` | `island_layout.tres` | `test_island.gd`, `test_island_authored.gd` | Hanya untuk tes/debug; jangan jadikan acuan dunia final |
| Debug di dunia | `src/levels/island/gather_debug.gd` | Input Map `debug_island_*` | `test_regression_hooks.gd` | Tombol F2–F5; lihat `PANDUAN_INPUT.md` |

---

## 3. Waktu, cuaca, atmosfer

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Jam game (satu-satunya) | `src/core/managers/day_night_manager.gd/.tscn` | `day_night_default.tres`, `day_night_config.gd` | `test_game_clock.gd`, `test_daynight_restart.gd` | Jangan tambah timer lain; pakai `advance/skip_time/get_time_scale` |
| Jam dunia nyata (06:00–18:00) | `src/core/clock/game_clock_format.gd` | `src/data/configs/environment/clock_format.tres` | `test_game_clock_format.gd` | Presentasi saja; siklus tidak berubah |
| Tint & transisi siang/sore/malam | `src/levels/components/environment/day_night_visual.gd/.tscn`, `day_light_curve.gd` | `day_night_visual_default.tres` | `test_environment_light.gd`, `test_day_light_curve.gd` | Satu `CanvasModulate`; jangan tambah yang kedua |
| Sapuan fajar/senja + arc matahari | `sun_sweep.gd`, `sun_sweep_overlay.gd`, `src/ui/hud/time/sun_arc.gd` | `sun_config.tres` | `test_sun_sweep.gd` | Arah/durasi di `SunConfig` |
| Cuaca (Cerah/Hujan/Kabut/Badai) | `src/core/managers/weather_manager.gd`, `src/ui/fx/weather_overlay.gd` | Bobot & multiplier di dalam `WEATHER_INFO` | `test_weather_manager.gd` | Dibuat runtime oleh `island.gd::_wire_weather()`; ubah bobot di script, bukan `.tres` |
| HUD waktu | `src/ui/hud/time/time_hud.gd/.tscn` | `clock_format.tres` | `test_game_clock_format.gd` | Read-only; hanya mendengar sinyal |
| Partikel ambient | `src/levels/components/environment/ambient_life.gd` | — | boot island | Kunang-kunang hanya malam |

---

## 4. Pemain: gerak, stat, kebutuhan

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Gerak & sprint | `src/entities/player/player.gd/.tscn` | `PlayerBaseStats`, `combat_config` | `test_sprint_blocks.gd`, `test_player_knockback.gd` | Kecepatan dari `StatsComponent`, jangan tulis `velocity` dari luar |
| Jongkok / wading | `wading_component.gd`, `motion_tell.gd`, `sneak_config.gd`, `wading_config.gd` | `sneak_config.tres`, `wading_config.tres` | `test_sneak.gd`, `test_wading.gd` | Mode gerak di `Player.set_sneaking/set_wading` |
| Kamera | `src/components/camera/camera_feel.gd` | `camera_feel_config.tres` | `test_fase3_camera_telegraph.gd` | Look-ahead/zoom/batas tepi di config |
| Cahaya pemain | `src/components/visual/player_light.gd` | `player_light_config.tres` | `test_daily_goals_and_light.gd` | Radius tanpa obor / dengan obor |
| Stat & modifier | `src/components/stats/stats_component.gd`, `stat_modifier.gd` | `src/data/stats/player_base_stats.gd` | `test_stats_component.gd` | Selalu lewat `add_modifier()` dengan `source_id` stabil |
| Kebutuhan (Hunger/Thirst/Fatigue) | `src/components/needs/needs_component.gd` | `needs_config.tres` | `test_needs_component.gd`, `test_needs_balance.gd`, `test_needs_rest_override.gd` | Drain/tier di config; Fatigue punya cap |
| Regen HP | `health_regen_component.gd` | `health_regen_config.tres` | `test_health_regen.gd` | Jeda combat & kurva need |
| Status effect | `src/components/status/status_effects_component.gd`, `src/ui/hud/status/` | — | `test_status_effects.gd` | Efek baru = sumber modifier baru |

---

## 5. Item, tas, crafting

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Tas 12 slot + hotbar + equipment | `src/components/inventory/inventory_component.gd` | `inventory_config.tres` | `test_inventory_component.gd`, `test_tool_slots.gd` | API publik di komponen; jangan ubah isi slot langsung |
| Definisi item & efek | `src/data/resources/items/item_*.gd` | `src/data/items/*.tres`, `ItemCatalog.ALL` | `test_item_definitions.gd` | Item baru **wajib** masuk `ItemCatalog.ALL` |
| Ikon & item di tangan | `src/components/visual/held_item_visual.gd`, `Assets` | `assets/icons/items/<id>.png`, `assets/held/<id>.png`, `held_item_config.tres` | `test_docs_in_sync.gd`, `test_mission10_held_items.gd` | Nama file = `id` item |
| Panel tas / tooltip / urutkan / split | `src/ui/panels/inventory/bag_panel.gd`, `bag_slot.gd`, `item_tooltip.gd`, `tool_slot.gd` | — | `test_bag_panel.gd`, `test_fase4_inventory_ux.gd` | Refresh hanya dari sinyal inventory |
| Resep | `src/data/resources/crafting/recipe_definition.gd` | `src/data/recipes/*.tres` + `CraftingComponent.RECIPE_FILES` | `test_recipes.gd` | Resep baru **wajib** masuk `RECIPE_FILES` |
| Crafting (tangan/meja/api) | `src/components/crafting/crafting_component.gd` | `station_config.tres` | `test_crafting_component.gd`, `test_fase4_crafting.gd` | Konsumsi bahan atomik saat selesai |
| Panel stasiun | `src/ui/panels/station/station_panel.gd/.tscn`, `crafting_row.gd` | `station_config.tres` | `test_station_panel_craft.gd`, `test_crafting_panel.gd` | Mengunci gerak pemain, bukan pause dunia |
| QTE gesek batu | `src/components/crafting/fire_starter_controller.gd`, `src/ui/hud/crafting/` | `fire_starter_config.tres` | `test_fire_starter.gd` | RNG diinjeksi untuk tes |
| Kantung air | `item_catalog.gd` (`waterskin`), `RiverEdge` | `waterskin.tres`, `waterskin_empty.tres` | `test_fase3_waterskin.gd` | `use_result` menukar item |

---

## 6. Interaksi & gathering

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Framework tahan-E | `src/components/interaction/interactable.gd`, `interactor_component.gd`, `src/ui/hud/interaction/` | `interaction_config.tres` | `test_interaction.gd`, `test_interactor_selection.gd` | Turunan `Interactable`; jangan baca input sendiri |
| Node resource & respawn | `src/entities/props/resource_node/resource_node.gd`, `chop_feedback.gd` | `src/data/gathering/*.tres` (9 definisi) | `test_resource_node.gd`, `test_mission7_trees.gd` | Tool gate, yield, respawn di `.tres` |
| Koper darurat | `src/entities/props/suitcase/emergency_suitcase.gd` | — | `test_island_props.gd` | Sekali pakai |
| Minum di sungai | `river_edge.gd`, `river_drink_zone.gd` | — | `test_river_drink_zone.gd` | Efek bersama `RiverEdge.apply_drink()` |
| Item pickup | `src/entities/props/item_pickup.gd/.tscn` | `inventory_config.tres` | `test_inventory_component.gd` | Sisa item tetap di dunia |

---

## 7. Base, camp, struktur

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Base dinamis (B, Q) | `src/components/base/base_placement_controller.gd`, `src/levels/camp/base_placement_preview.gd`, `camp_anchor.gd`, `src/utils/base_site_rules.gd` | `base_site_config.tres` | `test_camp_anchor.gd`, `test_fase4_base_build.gd`, `test_mission10_base_preview.gd` | Pusat/radius dibaca lewat `CampAnchor`, jangan hardcode (0,0) |
| Registry & blueprint | `src/levels/camp/camp_controller.gd/.tscn`, `src/entities/camp/blueprint_slot.gd`, `camp_structure.gd` | `src/data/camp/*.tres` | `test_camp_controller.gd`, `test_blueprint_slot.gd`, `test_camp_structure.gd` | Blueprint rusak diblokir sebelum bahan diambil |
| Api unggun | `src/entities/camp/campfire/campfire.gd`, `campfire_refuel.gd` | `campfire_config.tres` | `test_campfire.gd`, `test_campfire_cold.gd`, `test_ember_snuff.gd`, `test_mission16_campfire_and_cook.gd` | Fuel, light, rest bonus, Ember Snuff |
| Meja kerja | `src/entities/camp/workbench/workbench.gd` | `station_config.tres` | `test_mission10_stations.gd` | Stasiun selalu aktif |
| Peti | `src/components/storage/chest_component.gd`, `src/entities/camp/chest/`, `src/ui/panels/chest/` | — | `test_chest.gd`, `test_chest_component.gd`, `test_mission7_chest.gd` | 24 slot; isi jatuh saat hancur |
| Tenda & Jaga Malam | `src/entities/camp/tent/`, `src/levels/camp/night_watch_controller.gd` | `tent_config.tres` | `test_tent.gd`, `test_night_watch_controller.gd` | Syarat tidur/jaga di config |
| Pagar | `src/levels/camp/fence_ring.gd`, `fence_geometry.gd`, `src/entities/camp/fence/` | `fence_config.tres` | `test_fence.gd` | Layer fisika `PhysicsLayers.FENCE_LAYER` |
| Repair (R) | `src/components/camp/repair_component.gd` | biaya di `StructureDefinition` | `test_repair_component.gd` | Biaya atomik saat selesai |

---

## 8. Tempur & fauna

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Serangan pemain | `src/components/combat/combat_component.gd` | `combat_config.tres` | `test_combat_component.gd`, `test_combat_input.gd` | Auto-attack hanya HOSTILE; manual memicu provokasi |
| Terima damage / dodge / knockback | `player_damage_receiver.gd`, `health_component.gd` | `combat_config.tres`, `run_config.tres` | `test_player_damage_receiver.gd`, `test_player_knockback.gd`, `test_respawn_protection.gd` | Dodge tanpa i-frame (keputusan owner) |
| Juice tempur | `combat_feedback.gd`, `src/ui/feedback/floating_text.gd`, `src/ui/hud/fx/` | `juice_config.tres` | `test_juice.gd`, `test_feedback_hud.gd` | Menghormati `SettingsService` |
| Indikator target | `target_indicator.gd` | — | `test_fase2_navigation.gd` | Anak Player |
| Fauna dasar | `src/entities/fauna/fauna_base.gd` | `fauna_config.gd`, `body_*.tres` | `test_fauna_base.gd`, `test_mission10_physics_matrix.gd` | Temperamen tiap tick; massa lewat `BodyProfileApplier` |
| Babi hutan | `src/entities/fauna/wild_boar/wild_boar.gd/.tscn` | `boar_config.tres` | `test_wild_boar.gd`, `test_boar_daytime_peace.gd`, `test_boar_mass.gd` | Bite/dash/leash/aggro di config |
| Rusa | `src/entities/fauna/island_deer/island_deer.gd/.tscn` | `deer_config.tres` | `test_island_deer.gd`, `test_deer_alert.gd`, `test_mission10_deer_first_hit.gd` | State WANDER→ALERT→STARTLE→FLEE |
| AI kejar kelompok | `src/components/fauna/chase_coordinator.gd` | `boar_config.tres` (`smart_chase_enabled`) | `test_chase_coordinator.gd` | Matikan flag = perilaku lama persis |
| Pemisah badan | `src/components/fauna/body_separation.gd` | `body_*.tres` | `test_mission10_body_separation.gd`, `test_mission11_drag_real.gd` | Contact-stop di `FaunaBase._wander()` |

---

## 9. Malam, raid, populasi

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Kuota fauna & aturan fajar | `src/core/managers/fauna_quota.gd` | `fauna_quota.tres` | `test_fauna_quota.gd`, `test_base_resource_keepout.gd` | Cap harian, refill fajar, anti-softlock rescue |
| Spawner malam | `src/core/managers/night_spawner.gd` | `night_scaling.tres` | `test_night_spawner.gd`, `test_night_scaling_config.gd` | Tabel 3/4/5/6/7/9/12, interval, multiplier |
| Raid terjadwal | `src/core/managers/raid_director.gd`, `src/ui/hud/night/raid_warning_hud.gd` | `raid_config.tres` | `test_raid_director.gd` | Mode `EVENT_ONLY`, cap, warning |
| Beku game (pause/death) | `src/core/managers/freeze_controller.gd` | `run_config.tres` | `test_freeze_controller.gd` | Berbasis alasan; skala waktu dipulihkan persis |
| HUD malam | `src/ui/hud/night/night_survival_hud.gd`, `night_banner.gd` | — | `test_mission7_hud.gd` | Read-only |

---

## 10. Progresi, kematian, endgame

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Proficiency (XP, passive, debuff) | `src/components/proficiency/proficiency_component.gd` | `proficiency_config.tres` | `test_proficiency_component.gd`, `test_bag_proficiency.gd` | Level disimpan di `StatsComponent`, XP di sini |
| Kematian & respawn | `src/core/managers/death_controller.gd`, `src/ui/menus/death_screen.gd/.tscn` | `run_config.tres`, `PlayerBaseStats` | `test_death_controller.gd`, `test_fase5_respawn_tokens.gd` | Token, loot bag, debuff, proteksi |
| Loot bag | `src/entities/props/loot_bag/` | — | `test_loot_bag.gd` | Isi 12 slot tas; equipment tetap |
| Game over permanen | `src/ui/menus/game_over_screen.gd` | — | `test_game_over_screen.gd` | Cutscene + Mulai Baru |
| Victory / beacon | `src/core/managers/endgame_controller.gd`, `src/entities/props/beacon/signal_beacon.gd`, `src/ui/hud/endgame/` | — | `test_endgame_controller.gd`, `test_signal_beacon.gd` | Flare dikonsumsi saat menang |
| Ringkasan run | `src/utils/run_summary.gd`, `src/core/managers/daily_run_stats.gd` | `dawn_recap_config.tres` | `test_fase5_summary.gd`, `test_daily_goals_and_light.gd` | Murni; angka dari sinyal yang ada |

---

## 11. Audio, simpan-lanjut, setelan

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Playback & bus | `src/core/managers/audio_manager.gd` (autoload) | `default_bus_layout.tres`, `audio_registry.tres` | `test_audio_manager.gd` | Cue tanpa file = diam, aman di headless |
| Bridge ke gameplay | `src/core/managers/island_audio_bridge.gd` | — | `test_audio_manager.gd` | Satu tempat untuk semua hook sinyal |
| Cue & panduan audio | `src/data/resources/audio/audio_cue_definition.gd`, `src/core/docs/audio_guide_generator.gd` | `assets/audio/<kategori>/<key>[_N].ogg` | `test_audio_guide_sync.gd` | Cue baru → registry + file, lalu regenerate |
| Simpan/lanjutkan | `src/core/managers/save_service.gd`, `main_menu.gd` (tombol Lanjutkan) | `user://save_run.json` (`FORMAT_VERSION`) | `test_point5_stability_and_save.gd` | Field baru: `capture_island` + `apply_to_island` + naikkan versi |
| Setelan pemain | `src/core/managers/settings_service.gd` | `user://settings.cfg` | `test_pause_menu.gd` | Toleran file hilang/rusak |

---

## 12. Dunia & aset

| Fitur | Primary code | Data/config | Tests | To change |
|---|---|---|---|---|
| Fasad sumber dunia | `src/levels/world/world_rules.gd`, `world_source.gd` | — | `test_world_rules.gd` | Semua gameplay lewat fasad ini |
| Dunia FORMULA | `formula_world.gd`, `island_zones.gd`, `island_builder.gd` | `island_layout.tres` | `test_world_golden.gd` | Angka lama tidak boleh berubah |
| Dunia AUTHORED | `authored_world.gd`, `zone_area.gd`, `resource_area.gd`, `zone_grid.gd`, `authored_world_source.gd` | `world_config.tres`, `scenes/main/main.tscn` | `test_authored_world.gd`, `test_world_zone_grid.gd`, `test_island_authored.gd` | Marker wajib, tombol "Validasi dunia" |
| Validator & overlay | `world_validator.gd`, `world_debug_overlay.gd`, `tools/validate_world.gd` | `world_config.tres` | `test_world_validator.gd` | Kode W001-W017; overlay tombol O |
| Controller dunia | `world_controller.gd` | `world_config.tres` | `test_world_controller_authored.gd` | Fallback ke FORMULA saat scene gagal |
| Slot aset / SpriteFrames | `src/core/assets/assets.gd`, `resolved_visual.gd`, `visual_slot.gd`, `visual_driver.gd` | `asset_registry.tres`, `asset_config.tres` | `test_assets_core.gd`, `test_assets_spriteframes.gd`, `test_visual_slot.gd` | `.tres` menang atas PNG; nama file = kunci |
| Cek aset | `tools/check_assets.gd` | — | `test_docs_in_sync.gd` | Jalankan setelah menambah art |

---

## 13. Dokumentasi & generator

| Fitur | Primary code | Output | Tests |
|---|---|---|---|
| Generator panduan | `src/core/docs/guides_generator.gd`, `tools/generate_guides.gd` | `ASSET_GUIDE.md`, `CONFIG_GUIDE.md` | `test_docs_in_sync.gd` |
| Generator audio | `src/core/docs/audio_guide_generator.gd` | `AUDIO_GUIDE.md` | `test_audio_guide_sync.gd` |
| Generator dunia | `src/core/docs/world_guide_generator.gd` | `WORLD_BUILDING_GUIDE.md` | `test_world_guide_sync.gd` |
| Generator input | `src/core/docs/input_guide_generator.gd`, `tools/generate_input_guide.gd` | `PANDUAN_INPUT.md` | `test_docs_in_sync.gd` |

**Aturan generator:** file `.tres` yang dimiliki generator akan **ditimpa**.
Ubah angka di generator, bukan di Inspector. Peta pemilik ada di
`CONFIG_GUIDE.md` → "Peta pemilik file".
