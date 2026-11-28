# Daftar Aset Audio yang Belum Ada

Dokumen ini mencatat cue dari [AUDIO_GUIDE.md](AUDIO_GUIDE.md) yang **belum memiliki file audio** di folder `assets/audio/`.
Untuk daftar lengkap sistem audio dan **103 dari 104 cue (+2 layer pantai) yang sudah terpasang dan aktif di game**, lihat [AUDIO_STATUS.md](AUDIO_STATUS.md).

> Spesifikasi teknis lengkap (format `.ogg` 44.1 kHz, mono/stereo, loudness, loop point) mengikuti [AUDIO_GUIDE.md](AUDIO_GUIDE.md).

## Ringkasan

| Kategori | Total di Panduan | Sudah Terpasang | Belum Ada | Catatan |
| --- | :---: | :---: | :---: | --- |
| Musik (`music/`) | 7 | **7** | **0** | Semua track musik & sting sudah lengkap |
| Ambience (`ambience/`) | 5 (+2 layer) | **5** (+2 layer) | **0** | Semua ambience & transisi fajar/senja sudah lengkap |
| SFX (`sfx/`) | 80 | **80** | **0** | Seluruh 80 cue SFX beserta varian `_1.._4` sudah lengkap |
| UI (`ui/`) | 12 | **11** | **1** | Tersisa `ui_splash_sting` (Opsional / Prioritas 3) |
| **Total** | **104** | **103** *(+2 layer)* | **1** | **Seluruh Prioritas 1 (Wajib) dan Prioritas 2 (Penting) sudah 100% lengkap** |

---

## 1. Cue yang Belum Ada (1/104)

| Status | Cue | Pola File | Prioritas | Durasi | Varian | Bus | Deskripsi & Hook |
| :---: | --- | --- | :---: | --- | :---: | :---: | --- |
| [ ] | `ui_splash_sting` | `res://assets/audio/ui/ui_splash_sting.ogg` | 3 (Opsional) | 2 s | 1 | UI | Sting singkat saat setiap logo muncul di layar pembuka.<br>Hook: `SplashScreen.entry_started` |

---

## 2. Catatan Pembersihan Opsional

- Beberapa cue yang sebelumnya dipasang dari asset pack tunggal (seperti `ui_click.ogg`, `player_hurt.ogg`, `gathering_chop_hit.ogg`) kini sudah memiliki versi varian resmi (`_1.ogg`..`_4.ogg`).
- `AudioManager` secara otomatis memprioritaskan file varian (`_1.._N.ogg`) sehingga file tunggal lama tidak ikut diputar, namun file tunggal lama tersebut boleh dihapus nanti jika ingin merapikan ukuran repositori.
