# Spec Deltas — di mana kode sengaja berbeda dari spec V8

Spec sumber: `docs/noneditable/spesifikasi_teknis_mekanisme_gameplay_V8.md`
(istilah di sini: **spec**). Dokumen ini **tidak menyalin** spec. Ia hanya
mencatat: "spec §x mengatakan A, kode melakukan B, karena …".

Gunanya: supaya AI (atau developer baru) tidak "memperbaiki" perilaku yang
memang disengaja, dan supaya angka yang benar bisa ditemukan tanpa membaca dua
dokumen sekaligus.

> **Status keakuratan:** butir di bawah direkam dari riwayat proyek (Mission
> 6–13, 20–26 Nov 2026) dan sebagian diverifikasi ulang dari kode pada
> 1 Des 2026. Angka yang bisa berubah ada di `.tres` — **cek `.tres`-nya**
> sebelum menganggap angka di sini final. Kalau kamu mengubah perilaku yang
> menyimpang dari spec, tambahkan baris di sini.

---

## 1. Deviasi yang sudah disetujui owner

| # | Spec | Yang dipakai kode | Alasan / catatan |
|---|---|---|---|
| 1 | Camp = 4 blueprint tetap | Ring pagar terpisah (`FenceRing`, ±20 segmen) + 4 blueprint | Pagar bukan struktur blueprint kelima |
| 2 | — (layer fisika tidak diatur) | `PhysicsLayers.FENCE_LAYER = 8` (bit 3) | `project.godot` tidak boleh diedit saat itu |
| 3 | Api unggun menyala saat dibangun | Dibangun **COLD**; refuel tidak menyalakan; ignition QTE 3 gesekan batu | `CampfireConfig.start_lit = false` |
| 4 | Batu dihabiskan saat mencoba menyalakan | Batu hanya hilang pada percobaan yang **gagal** | Lebih adil, sudah disetujui |
| 5 | Death: mayat tetap | Mayat memakai visual terpisah; fauna langsung `free()` | Kuota/spawn/soak tidak berubah |
| 6 | Jam tetap berjalan saat mati | Game dibekukan saat layar mati | Menggantikan aturan lama |
| 7 | Respawn langsung | Proteksi respawn 5 dtk nyata, musuh mengabaikan, kedip | `run_config.tres` |
| 8 | Drain needs sesuai tabel | Sudah dikalibrasi ulang beberapa kali; angka final ada di `needs_config.tres` (per 1 Des 2026: hunger 0.75 siang / 0.85 malam, thirst 0.65 / 0.75 per detik game) | Jangan pakai tabel spec tanpa cek `.tres` |
| 9 | Sprint terkunci saat Fatigue rendah | Tambahan: Hunger ≤ 30 juga mengunci sprint | Sprint block `&"hunger"` |
| 10 | Regen HP tidak ada | Regen pasif berskala min(Hunger, Thirst) | `health_regen_config.tres` |
| 11 | Flare tidak disebut dikonsumsi | Signal Flare **dikonsumsi** saat Victory | Keputusan Mission 7 |
| 12 | Rusa tidak dijamin saat rescue | `FaunaQuota.guarantee_deer_at_rescue = true` | Hide bisa soft-lock |
| 13 | Master Chef = +10 restore | Diterapkan lewat bonus campfire (`get_campfire_restore_bonus()`) | Tanpa hook konsumsi baru |
| 14 | Starter camp sesuai spec | Tambah `small_tree`; hitungan CAMP: twig 10, small_rock 8, small_tree 6 (total 153 node) | Mission 7 |
| 15 | — (jongkok tidak ada) | Jongkok **Ctrl**: kecepatan 0.55×, radius deteksi 0.6×, tanpa sprint | Tuning awal Mission 9 fase 4 |
| 16 | — (air tidak diatur) | Air sungai: kecepatan 0.55×, tanpa sprint | Idem |
| 17 | — (massa badan tidak diatur) | Profil massa LIGHT/MEDIUM/HEAVY; pemain & fauna tidak bisa saling menembus | Mission 10 |
| 18 | Knockback penuh | Rusa menerima 0.6×, babi 0.35× | `body_*.tres` |
| 19 | Penempatan base tidak dirinci | `base_place` (B) + `base_rotate` (Q/Shift+Q, 15°), snap grid 16 px | Satu action per fungsi |
| 20 | — (panel stasiun tidak ada) | Panel stasiun dibuka dengan **E**, mengunci gerak tanpa pause dunia | Mission 10 |
| 21 | Item di tangan tidak ada | Hanya state visual, tanpa aturan gameplay | `HeldItemVisual` |
| 22 | — (pause berlapis tidak ada) | Esc menutup lapisan UI paling atas dulu (`UiBackStack`) | Mission 10 |
| 23 | — (aturan jarak spawn) | Tambahan jarak minimum 60 px dari penanda lain (`SpawnClearance`) | Di samping aturan 600 px |
| 24 | — (anti-seret fauna) | Fauna non-chasing berhenti mendorong badannya saat kontak pemain | Contact-stop, tanpa `motion_mode` baru |
| 25 | — (prioritas aset) | SpriteFrames `.tres` menang atas strip PNG | Mission 12 |
| 26 | — (transisi langit) | Sapuan fajar dari `dawn_side`, senja dari seberang; `sweep_enabled=false` = fade lama | Mission 13 |
| 27 | Satu dunia | Dua mode: FORMULA (default lama) dan AUTHORED (scene polygon/tilemap) | Mission 13; produksi memakai AUTHORED |

---

## 2. Sistem yang tidak ada di spec V8

Sistem ini ditambahkan setelah spec dan tidak punya padanan bagian di sana.
Kalau mengubahnya, tidak perlu mencari "spec §" — cukup jaga kontrak di
`FEATURE_MAP.md`.

| Sistem | File inti | Catatan |
|---|---|---|
| Splash screen + preload | `src/ui/menus/splash_screen.gd`, `splash_sequencer.gd` | Scene pertama; memuat menu di latar |
| Menu beranimasi | `main_menu_animated.tscn`, `main_menu_animator.gd` | Pengganti tampilan `main_menu.tscn` |
| Prolog & cutscene akhir | `prologue_cutscene.gd`, `prologue_sequencer.gd`, `ending_cutscene.tscn`, `gameover_cutscene.tscn` | Slide dari `PrologueConfig`, audio per `FxPreset` |
| Audio playback penuh | `src/core/managers/audio_manager.gd`, `island_audio_bridge.gd` | 103/104 cue, bus, ducking, ambience crossfade |
| Cuaca | `src/core/managers/weather_manager.gd`, `src/ui/fx/weather_overlay.gd` | 4 cuaca, pengali drain api/needs, roll periodik |
| Simpan-lanjut | `src/core/managers/save_service.gd` | Parsial; lihat `AI_CONTEXT.md` §7 |
| Tujuan harian + rekap fajar | `daily_goal*.gd`, `daily_run_stats.gd`, `dawn_recap_hud.gd` | Data di `daily_goals.tres` |
| Kompas & penanda | `camp_arrow.gd`, `loot_arrow.gd`, `compass_config.tres` | Panah base, penanda tas, indikator target |
| Kamera & cahaya pemain | `camera_feel.gd`, `player_light.gd` | Look-ahead, zoom, batas tepi, radius obor |
| Status effect | `status_effects_component.gd`, `status_effect_hud.gd` | Buff/debuff berbasis modifier |
| AI kejar kelompok | `chase_coordinator.gd` | Separation, slot, token serang; bisa dimatikan |
| HUD visibility & toast | `hud_visibility_controller.gd`, `toast_hud.gd` | Kanal umpan balik |

---

## 3. Pertanyaan desain yang masih terbuka

Ini bukan bug; ini keputusan yang belum final. Jangan "menyelesaikannya" tanpa
konfirmasi owner.

1. **Fajar Hari 7** — spec mengatur aturan fajar Hari 2–6; fajar yang memulai
   Hari 7 tidak eksplisit. Kode saat ini memperlakukan aturan yang sama.
2. **Ketergantungan Meja Kerja untuk Signal Flare** — flare di-craft di
   Workbench; kalau Workbench hancur di akhir, pemain harus membangunnya lagi.
   Apakah ini tekanan yang diinginkan?
3. **Dodge tanpa i-frame** — sudah dipakai dan diuji, tetapi belum ada sign-off
   eksplisit di dokumen.
4. **`PlayerBaseStats.max_respawn_tokens`** — `DeathController` memakai
   konstanta `RESPAWN_TOKENS = 3` dengan fallback ke stat. Apakah stat ini
   seharusnya menjadi satu-satunya sumber?
5. **Tidur Tenda** — `skip_seconds` 45 dtk (≈1,8 jam game); belum ada pilihan
   "tidur sampai pagi".
6. **Obor** — punya radius lebih besar tetapi belum punya durasi/habis.
7. **Penanda tas** — hanya menunjuk tas terdekat bila ada beberapa.
8. **Ukuran tile 32 px** — belum diputuskan untuk semua tileset final.
9. **Weather** — apakah cuaca harus memengaruhi gameplay lebih jauh (visibilitas,
   deteksi fauna), atau tetap pengali drain + visual?

---

## 4. Cara memakai dokumen ini saat memberi tugas ke AI

Sertakan kalimat ini di prompt:

> "Sebelum mengubah perilaku gameplay, baca `docs/editable/SPEC_DELTAS.md`.
> Kalau perubahanmu menyimpang dari spec V8, tambahkan baris baru di sana
> dengan nomor bagian spec, perilaku baru, dan alasannya. Jangan mengubah
> `docs/noneditable/`."
