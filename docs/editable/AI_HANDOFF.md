# Menyerahkan Proyek Ini ke AI (Panduan Handoff)

Dokumen ini menjawab satu pertanyaan: **dokumen mana yang harus saya berikan ke
AI, dan mengapa**, supaya AI langsung tahu di mana harus memperbaiki bug atau
menambah fitur — tanpa menebak-nebak dan tanpa merusak bagian lain.

Aturan dasar: **kode adalah sumber kebenaran.** Dokumen menjelaskan *niat* dan
*peta*; kalau dokumen bertentangan dengan kode, percayai kode lalu perbaiki
dokumennya.

---

## 1. Selalu berikan dua dokumen ini

| Dokumen | Kenapa wajib |
|---|---|
| [`AI_CONTEXT.md`](AI_CONTEXT.md) | Menjelaskan alur scene yang sebenarnya (splash → menu → prolog → `scenes/main/main.tscn`), autoload, kontrak tiap sistem inti, perintah menjalankan tes, aturan arsitektur, dan jebakan yang sudah diketahui. Tanpa ini AI akan memakai asumsi lama (mis. mengira `main_menu.tscn` adalah scene utama). |
| [`FEATURE_MAP.md`](FEATURE_MAP.md) | Peta fitur → file kode → file tes → resep perubahan. Inilah yang membuat AI "tahu persis di mana". Satu baris di tabel ini biasanya cukup untuk mengarahkan AI ke file yang benar. |

Kalau hanya bisa memberi satu: beri `FEATURE_MAP.md` + potongan `AI_CONTEXT.md`
yang relevan.

---

## 2. Tambahkan sesuai jenis tugas

| Tugas | Dokumen tambahan | Alasan |
|---|---|---|
| Memperbaiki bug gameplay (angka, AI, combat, crafting) | `SPEC_DELTAS.md` + bagian spec V8 yang relevan | Mengetahui angka yang **seharusnya** dan deviasi yang sudah disetujui owner, sehingga AI tidak "memperbaiki" sesuatu yang memang disengaja. |
| Menambah fitur gameplay baru | `architecture.md` + `SPEC_DELTAS.md` + bagian spec | Aturan struktur, arah dependensi, dan batas scope. |
| Mengubah tampilan/UI | `architecture.md` §UI + `ASSET_GUIDE.md` (bagian yang relevan saja) | Memisahkan HUD read-only dari panel interaktif, dan menjelaskan pipeline aset. |
| Menyentuh angka balance | `CONFIG_GUIDE.md` (cari nama `.tres`-nya) | Menunjukkan file pemilik angka dan generator yang menimpanya. |
| Menambah/mengubah suara | `AUDIO_GUIDE.md` + `AUDIO_STATUS.md` + `AUDIO_MISSING.md` | Kontrak cue, bus, pola nama file, dan apa yang sudah terpasang. |
| Mengubah peta/dunia | `WORLD_BUILDING_GUIDE.md` | Dua mode dunia (FORMULA/AUTHORED), marker wajib, validator W001-W017. |
| Menambah tombol/keybind | `PANDUAN_INPUT.md` + `PANDUAN_MODUL.md` §22 | Tabel Input Map dijaga tes; action baru wajib punya "purpose". |
| Menyambung modul ke scene | `PANDUAN_MODUL.md` | Susunan node dan cara wiring yang sudah dipakai. |
| Menyelesaikan sisa pekerjaan MVP | `MVP_CHECKLIST.md` | Status per item, mana yang sudah ada vs belum, dan prioritas. |
| Refactor besar / modul baru | `architecture.md` penuh | Kepemilikan domain dan aturan komposisi. |

**Jangan** menempelkan semuanya sekaligus. `CONFIG_GUIDE.md` (3.600+ baris),
`ASSET_GUIDE.md`, dan `PANDUAN_MODUL.md` (1.900+ baris) menghabiskan konteks dan
mengaburkan informasi penting. Ambil bagian yang relevan, atau suruh AI membaca
file tertentu setelah ia tahu nama file-nya dari `FEATURE_MAP.md`.

---

## 3. Dokumen non-editable: jangan disalin, tapi tetap dibaca

`docs/noneditable/` berisi dua dokumen sumber:

- `spesifikasi_teknis_mekanisme_gameplay_V8.md` — angka final gameplay.
- `MVP_dan_Daftar_Pekerjaan_RTRw_Studio.docx.md` — scope dan pembagian kerja.

Keduanya **input**, bukan dokumen kerja. AI boleh membacanya, tetapi tidak boleh
mengubahnya.

**Jangan menyalinnya ke `docs/editable/`.** Salinan akan menjadi sumber
kebenaran kedua yang cepat basi, dan setelah itu tidak ada yang tahu mana yang
benar. Yang benar-benar dibutuhkan AI bukan salinan spec, melainkan:

1. bagian spec yang relevan dengan tugas (biasanya 1–2 halaman), dan
2. catatan deviasi yang sudah disetujui → [`SPEC_DELTAS.md`](SPEC_DELTAS.md).

`SPEC_DELTAS.md` sengaja dibuat sebagai dokumen editable: isinya merujuk nomor
bagian spec ("spec §7.4") tanpa menyalin teksnya, jadi kalau spec berubah,
rujukannya tetap jelas dan tidak ada duplikasi.

Kalau suatu saat benar-benar perlu menyalin spec (mis. untuk memberi anotasi
"ini sudah diimplementasikan di file X"), buat salinan baru di
`docs/editable/spec_V8_annotated.md` dan tulis di baris pertama bahwa itu
**turunan** dari file non-editable, dengan tanggal salin. Jangan pernah mengedit
file aslinya, dan jangan mengganti rujukan ke file asli dengan salinan itu.

---

## 4. Template prompt yang bisa langsung dipakai

### A. Memperbaiki bug

```text
Kamu bekerja di repo Godot 4.7.2 "gimersia-2026" (GDScript).

Baca dulu, dalam urutan ini:
1. docs/editable/AI_CONTEXT.md
2. docs/editable/FEATURE_MAP.md  (cari fitur "<FITUR>")
3. docs/editable/SPEC_DELTAS.md  (kalau menyentuh angka/perilaku gameplay)
4. src/... file yang ditunjuk FEATURE_MAP untuk fitur itu
5. tests/unit/<tes terkait>.gd

Bug: <gejala yang terlihat>
Cara mereproduksi: <langkah / scene / tombol debug>
Yang diharapkan: <perilaku benar>

Aturan: kode adalah sumber kebenaran. Perbaiki penyebabnya, jangan melemahkan
tes. Jalankan hanya tes yang relevan lebih dulu, lalu sebutkan perintah dan
hasilnya. Jangan mengubah angka balance tanpa menyebut file .tres dan
generatornya. Kalau kamu menyimpang dari spec, catat di SPEC_DELTAS.md.
```

### B. Menambah fitur

```text
Kamu bekerja di repo Godot 4.7.2 "gimersia-2026" (GDScript).

Baca dulu:
1. docs/editable/AI_CONTEXT.md (§1 alur scene, §5 aturan arsitektur, §6 checklist)
2. docs/editable/FEATURE_MAP.md
3. docs/editable/architecture.md (bagian domain yang relevan)
4. docs/noneditable/spesifikasi_teknis_mekanisme_gameplay_V8.md bagian <§x>

Fitur yang diminta: <deskripsi>
Batasan: <jangan ubah X / harus tetap kompatibel dengan save / dsb>

Ikuti checklist §6 AI_CONTEXT: taruh angka di .tres milik generator yang tepat,
daftarkan item/resep/action/audio baru di registri yang disebut di sana, tambah
tes GUT di tests/unit/, wiring lintas node hanya di src/levels/island/island.gd,
lalu perbarui FEATURE_MAP.md dan MVP_CHECKLIST.md.
```

### C. Melanjutkan pekerjaan yang tertunda

```text
Baca docs/editable/MVP_CHECKLIST.md bagian <nomor> dan
docs/editable/AI_CONTEXT.md §7 (known gaps). Pilih item pertama yang belum
dicentang, jelaskan rencanamu dalam 5 baris, lalu kerjakan sampai tes relevan
lulus. Jangan mengerjakan item lain.
```

---

## 5. Cara menjaga dokumen tetap akurat

Setiap kali selesai mengubah kode, minta AI melakukan ini (atau lakukan sendiri):

1. Perbarui baris fitur di `FEATURE_MAP.md` kalau file/tes berubah.
2. Centang item di `MVP_CHECKLIST.md` hanya kalau kode + tes sudah ada.
3. Catat deviasi baru di `SPEC_DELTAS.md` (angka, alasan, file).
4. Kalau menyentuh `.tres`/item/resep/audio/input, jalankan generator:
   `GODOT --headless --path . -s tools/generate_guides.gd` dan
   `tools/generate_input_guide.gd`.
5. Jalankan `tests/unit/test_docs_in_sync.gd` — tes ini gagal kalau panduan
   generated tidak sinkron.
6. Perbarui baris "Last verified" di `AI_CONTEXT.md` dengan tanggal dan apa
   yang benar-benar dicek.

Dokumen yang basi lebih berbahaya daripada tidak ada dokumen: AI akan
mempercayainya. Kalau tidak sempat memperbarui semuanya, perbarui
`AI_CONTEXT.md` §7 (known gaps) supaya kebasian itu tercatat.
