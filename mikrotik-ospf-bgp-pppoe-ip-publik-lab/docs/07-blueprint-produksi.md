# 07 · Blueprint Eksekusi Lapangan Bogor & POP Nangrang

Arsitektur yang teruji di lab dapat diterapkan ke produksi dengan mengganti **lima parameter** sesuai dokumen alokasi resmi perusahaan dan IDC.

## 7.1 Tabel konversi parameter lab → produksi

| # | Komponen | Nilai lab | Pengganti di lapangan Bogor | Menu yang disesuaikan |
|---|---|---|---|---|
| 1 | **IP loopback router (/32)** | CCR `10.255.255.1/32` · POP `10.255.255.2/32` | IP loopback manajemen internal tiap router produksi | IP › Addresses, OSPF Router ID, BGP Router ID, PPP Local Address |
| 2 | **IP P2P VLAN 1714** | CCR `10.17.14.2/30` · IDC `10.17.14.1/30` | Subnet P2P resmi dari lembar teknis IDC Bogor | IP › Addresses (`vlan1714-idc`), BGP Remote Address |
| 3 | **ASN** | Local `65001` · IDC `65000` | ASN resmi perusahaan (APNIC/IDNIC) dan ASN upstream IDC | Routing › BGP › Instances & Connections (Remote AS) |
| 4 | **Blok IP publik & pool** | `203.0.113.0/24` · pool `.10`–`.50` | Prefix publik asli milik perusahaan yang diiklankan via eBGP | Blackhole route, address list `bgp-networks`, filter BGP & OSPF, IP Pool |
| 5 | **Port fisik trunk & akses** | CCR `ether1` · POP `ether1` & `ether2` | Port SFP+/Ethernet sesuai patch panel rak Bogor & Nangrang | Interfaces › VLAN (parent), PPPoE Server Interface |

> [!IMPORTANT]
> Baca [catatan review](08-catatan-review.md) sebelum cutover — ada beberapa hal (default route, ASN/prefix dokumentasi, OSPF ke upstream) yang perlu dikonfirmasi untuk produksi.

## 7.2 Checklist prosedur kerja lapangan

- [ ] **Tahap A — Layer 1 & 2.** Transceiver SFP/SFP+ dan patch cord fiber ke port trunk menuju switch IDC terpasang; lampu link menyala (status **RS** di Interfaces).
- [ ] **Tahap B — Pengalamatan dasar & uji P2P IDC.** Pasang loopback pada `lo`, buat `vlan1714-idc`, pasang IP P2P dari IDC, lalu `ping 10.17.14.1` hingga **0 % packet loss**.
- [ ] **Tahap C — Backbone OSPF.** Aktifkan OSPFv2 di Core dan POP; neighbor mencapai **Full**; loopback POP `/32` muncul di tabel routing Core dengan flag **DAo**.
- [ ] **Tahap D — Cutover eBGP dengan IDC.** Pasang blackhole blok publik, aktifkan `bgp-out-idc` & `bgp-in-idc`, nyalakan BGP Connection. Pastikan **Sessions = established**, default route `0.0.0.0/0` masuk (flag **DAb**), dan blok publik tampil di **Advertisements**.
- [ ] **Tahap E — Aktivasi & uji terima pelanggan PPPoE POP Nangrang.** Konfigurasikan pool publik, profile unnumbered (Local Address = loopback POP), redistribute connected terfilter. Uji dial dengan akun uji, cek rute `/32` (**DAo**) di Core, verifikasi IP publik lewat layanan cek IP di browser dan `tracert 8.8.8.8`.

```mermaid
flowchart LR
    A["A · Layer 1/2<br/>link SFP menyala"] --> B["B · P2P IDC<br/>ping 10.17.14.1"]
    B --> C["C · OSPF Full<br/>DAo loopback POP"]
    C --> D["D · eBGP established<br/>default route DAb"]
    D --> E["E · PPPoE publik<br/>/32 DAo + cek IP"]
```

## 7.3 Master script

Skrip lengkap siap tempel (per tahap) ada di folder `configs/`:

| Perangkat | Berkas | Tahap |
|---|---|---|
| CCR2004-CORE (Datacenter Bogor) | [`configs/ccr2004-core.rsc`](../configs/ccr2004-core.rsc) | 1 · 2 · 3 |
| RB450Gx4-DISTRIB (POP Nangrang) | [`configs/rb450gx4-pop-nangrang.rsc`](../configs/rb450gx4-pop-nangrang.rsc) | 2 · 4 |

Cara memakainya: upload ke **Files**, buka **New Terminal**, lalu tempel **per blok tahap** (jangan seluruh file sekaligus) dan lakukan verifikasi sebelum lanjut. Perintah `add` bersifat menambah, jadi jalankan sekali per tahap.
