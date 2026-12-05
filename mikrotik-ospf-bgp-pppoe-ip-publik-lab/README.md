<div align="center">

# 🌐 Lab ISP: Loopback · OSPF · eBGP · Unnumbered PPPoE IP Publik

**Interkoneksi Datacenter Bogor (IDC, VLAN 1714) — CCR2004-CORE — POP Nangrang (RB450Gx4) — Client PPPoE**
*MikroTik RouterOS v7 · diuji pada perangkat fisik · Desember 2026*

![RouterOS](https://img.shields.io/badge/RouterOS-7.24-1d6fd8)
![OSPF](https://img.shields.io/badge/OSPFv2-Area%200.0.0.0-0e9f8e)
![BGP](https://img.shields.io/badge/eBGP-AS%2065001%20%E2%86%94%2065000-7c4dcc)
![PPPoE](https://img.shields.io/badge/PPPoE-Unnumbered-e8890c)
![Lab](https://img.shields.io/badge/uji-lab%20fisik-1f9d55)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

</div>

> Modul praktikum + blueprint deployment untuk menyalurkan **IP Publik murni (/32)** ke pelanggan PPPoE di POP,
> dengan identitas router **loopback**, routing internal **OSPF**, dan peering **eBGP** terfilter ke datacenter.
> Lanjutan dari lab dasar [`mikrotik-isp-vlan-pppoe-l2tp-lab`](https://github.com/WYdfawyt/mikrotik-isp-vlan-pppoe-l2tp-lab) (VLAN trunk, PPPoE, L2TP/IPsec).

![Arsitektur end-to-end](images/diagram/arsitektur-end-to-end.png)

---

## ✨ Inti Desain dalam 4 Pilar

| # | Pilar | Manfaat | Dokumen |
|---|---|---|---|
| 1 | **IP Loopback `/32`** (`lo`) | Router ID OSPF/BGP yang tidak pernah turun saat kabel putus | [Tahap 1](docs/02-tahap1-loopback-vlan1714.md) |
| 2 | **OSPFv2 Backbone** (Area `0.0.0.0`, `ptp`, `passive`) | Rute internal & host `/32` pelanggan tersebar otomatis | [Tahap 2](docs/03-tahap2-ospf.md) |
| 3 | **eBGP terfilter** (AS 65001 ↔ 65000) + rute **blackhole** `/24` | Iklankan blok publik ke IDC, hanya terima default route, tanpa routing loop | [Tahap 3](docs/04-tahap3-ebgp.md) |
| 4 | **Unnumbered PPPoE** + *Longest Prefix Match* | 100 % IP publik terpakai pelanggan, tanpa NAT berlapis | [Tahap 4](docs/05-tahap4-pppoe-ip-publik.md) |

## 🗺️ Topologi Logis

```mermaid
flowchart LR
    IDC["IDC Datacenter Bogor<br/>AS 65000<br/>10.17.14.1/30"]
    CCR["CCR2004-CORE<br/>AS 65001 · lo 10.255.255.1/32<br/>blackhole 203.0.113.0/24"]
    POP["RB450Gx4-DISTRIB<br/>POP Nangrang<br/>lo 10.255.255.2/32"]
    CL["Client PPPoE<br/>203.0.113.50/32"]
    IDC <-->|"VLAN 1714 · eBGP · 10.17.14.0/30"| CCR
    CCR <-->|"VLAN 20 · OSPF ptp · 10.10.10.0/30"| POP
    POP -->|"ether2 · PPPoE unnumbered"| CL
```

## 🔁 Bagaimana Rute Pelanggan Sampai ke Internet

```mermaid
sequenceDiagram
    autonumber
    participant C as Client PPPoE
    participant P as POP Nangrang (RB450Gx4)
    participant K as CCR2004-CORE
    participant I as IDC Bogor (AS 65000)
    C->>P: Dial PPPoE (client-publik)
    P-->>C: IP 203.0.113.50/32, gateway 10.255.255.2 (unnumbered)
    Note over P: Rute host 203.0.113.50/32 terbentuk (DAC)
    P->>K: OSPF: 203.0.113.50/32 (redistribute connected + filter ospf-out-pop)
    K->>I: eBGP: hanya 203.0.113.0/24 (filter bgp-out-idc)
    I-->>K: eBGP: hanya 0.0.0.0/0 (filter bgp-in-idc)
    Note over K: Longest Prefix Match: /32 menuju POP, sisa /24 menuju blackhole
```

## 🧮 Rencana IP, VLAN & ASN (nilai lab)

| Segmen | Perangkat | Interface | Alamat / ASN |
|---|---|---|---|
| Loopback Core | CCR2004-CORE | `lo` | `10.255.255.1/32` |
| Loopback POP | RB450Gx4-DISTRIB | `lo` | `10.255.255.2/32` |
| Uplink IDC | CCR2004-CORE | `vlan1714-idc` (ether1) | `10.17.14.2/30` (lawan `10.17.14.1/30`) |
| Link distribusi | CCR ↔ POP | `vlan20-distrib` (ether1) | `10.10.10.1/30` ↔ `10.10.10.2/30` |
| WAN lab / VPN | CCR2004-CORE | `vlan10-wan` (ether1) | `192.168.4.19/24` (DHCP) |
| Klien privat | RB450Gx4-DISTRIB | PPPoE server (ether2) | `172.16.10.0/24` (NAT) |
| **Blok IP publik** | CCR & POP | blackhole + pool | `203.0.113.0/24` (pool `.10`–`.50`) |
| **ASN** | CCR ↔ IDC | BGP instance | Local `65001` ↔ Remote `65000` |

## ✅ Status Verifikasi

| Komponen | Status | Bukti |
|---|---|---|
| Loopback `lo` & `vlan1714-idc` Running | ✅ lab | [screenshot 03](images/screenshot/03-interfaces-lo-vlan1714.jpg), [04](images/screenshot/04-ip-addresses-ccr.png) |
| OSPF neighbor **Full** + rute `DAo` + ping 0 % loss | ✅ lab | [05](images/screenshot/05-ospf-neighbors-full.png), [07](images/screenshot/07-routes-ospf-loopback-pop-dao.png), [08](images/screenshot/08-ping-loopback-pop.png) |
| Blackhole, filter, BGP instance & connection terkonfigurasi | ✅ lab | [09](images/screenshot/09-route-blackhole-203.0.113.0-24.png)–[13](images/screenshot/13-cli-bgp-connection-detail.jpg) |
| PPPoE IP publik `203.0.113.50/32` + rute `/32` di Core (`DAo`) | ✅ lab | [15](images/screenshot/15-ppp-active-client-publik.png), [19](images/screenshot/19-routes-ccr-host-32-dao.png) |
| Sesi BGP **established** dengan IDC & internet via IP publik | ⏳ menunggu kabel IDC Bogor | [catatan](docs/08-catatan-review.md) |

## 🚀 Urutan Pengerjaan

1. **Prasyarat:** lab dasar selesai (trunk VLAN 20, PPPoE regular, VPN L2TP) → [repo lab dasar](https://github.com/WYdfawyt/mikrotik-isp-vlan-pppoe-l2tp-lab).
2. **Tahap 1** loopback + VLAN 1714 → **Tahap 2** OSPF → **Tahap 3** eBGP → **Tahap 4** PPPoE IP publik.
3. Setelah tiap tahap, cek verifikasinya sebelum lanjut.
4. Siap ke lapangan? Ikuti [blueprint produksi](docs/07-blueprint-produksi.md).

Skrip siap tempel per tahap: [`configs/ccr2004-core.rsc`](configs/ccr2004-core.rsc) · [`configs/rb450gx4-pop-nangrang.rsc`](configs/rb450gx4-pop-nangrang.rsc)

## 📚 Dokumentasi

| Berkas | Isi |
|---|---|
| [01 · Topologi & IP Plan](docs/01-topologi-dan-ip-plan.md) | Arsitektur, tabel IP/VLAN/ASN, pengkabelan, akses VPN L2TP/IPsec |
| [02 · Tahap 1](docs/02-tahap1-loopback-vlan1714.md) | Loopback `/32` & sub-interface VLAN 1714 (WinBox + CLI) |
| [03 · Tahap 2](docs/03-tahap2-ospf.md) | OSPFv2 di RouterOS v7: Instance, Area, Interface Template |
| [04 · Tahap 3](docs/04-tahap3-ebgp.md) | eBGP, blackhole `/24`, routing filter, BGP Instance v7.24+ |
| [05 · Tahap 4](docs/05-tahap4-pppoe-ip-publik.md) | Unnumbered PPPoE, Longest Prefix Match, NAT, klien Windows 11 |
| [06 · Troubleshooting](docs/06-troubleshooting.md) | 6 kendala nyata + 3 perintah diagnosa wajib |
| [07 · Blueprint produksi](docs/07-blueprint-produksi.md) | Konversi 5 parameter lab → Bogor, checklist cutover |
| [08 · Catatan review](docs/08-catatan-review.md) | Batasan lab, hal yang perlu dicek sebelum produksi |

## ⚠️ Catatan Penting

- `203.0.113.0/24` adalah blok **dokumentasi** (RFC 5737) dan `65000/65001` adalah ASN privat; di produksi ganti dengan alokasi resmi.
- Kredensial (`client-publik/123`, dll.) hanyalah kredensial **lab**.
- Skrip diasumsikan berjalan di atas konfigurasi lab dasar; baca bagian *Prasyarat* di tiap berkas `.rsc`.

## 🗂️ Struktur Repositori

```text
.
├── README.md
├── configs/        # skrip .rsc per perangkat (tempel per tahap)
├── docs/           # panduan 01–08
└── images/
    ├── diagram/    # arsitektur & alur paket
    ├── analogi/    # ilustrasi analogi tiap tahap
    ├── foto/       # foto pengkabelan lab
    └── screenshot/ # bukti WinBox / Windows / CLI
```

## 👤 Penyusun

**Cahaya Jaya Prabasa** — Network Engineer · D4 Teknik Telekomunikasi, Politeknik Negeri Semarang

Lisensi: [MIT](LICENSE)
