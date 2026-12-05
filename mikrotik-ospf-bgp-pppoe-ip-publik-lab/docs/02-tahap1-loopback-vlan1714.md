# 02 · Tahap 1 — Fondasi IP Loopback (/32) & Sub-Interface VLAN 1714

> **Tujuan:** router punya identitas permanen (`lo`) dan jalur tol khusus (VLAN 1714) menuju IDC Bogor.

## 2.1 Konsep & analogi

Kesalahan umum pemula: memakai IP yang menempel pada port fisik (`ether1`, `sfp-sfpplus1`) sebagai Router ID OSPF/BGP. Saat fiber putus atau SFP dicabut, port **DOWN**, IP ikut hilang dari tabel routing, dan seluruh sesi routing runtuh.

| Analogi | Penjelasan |
|---|---|
| **Loopback `lo` = alamat KTP permanen** | Interface virtual di dalam OS router; selama router menyala statusnya selalu **UP**. Dengan prefix `/32`, `10.255.255.1` menjadi identitas tunggal yang melekat pada CCR2004-CORE. |
| **VLAN 1714 = jalur tol khusus** | Satu kabel fisik dibagi menjadi beberapa lajur terpisah (802.1Q). `vlan1714-idc` di atas `ether1` memberi trafik eBGP/OSPF ke IDC jalur eksklusif `10.17.14.0/30`, terisolasi dari VLAN 20 (POP) dan manajemen. |

![Loopback vs VLAN 1714](../images/analogi/01-loopback-vs-vlan1714.png)

> [!NOTE]
> **RouterOS v6 vs v7:** di v6 loopback dibuat dari *bridge* kosong. Di v7 (7.24.1) sudah ada interface bawaan **`lo`** — cukup tempelkan IP `/32`.

## 2.2 Langkah — WinBox (CCR2004-CORE)

| # | Langkah | Menu | Isi |
|---|---|---|---|
| 1 | Pasang IP loopback | IP › Addresses › New | Address `10.255.255.1/32`, Interface `lo`, Comment `Loopback-CCR-Core` |
| 2 | Buat VLAN 1714 | Interfaces › VLAN › New | Name `vlan1714-idc`, VLAN ID `1714`, Interface `ether1` |
| 3 | IP point-to-point | IP › Addresses › New | Address `10.17.14.2/30`, Interface `vlan1714-idc`, Comment `P2P-OSPF-BGP-IDC` |

## 2.3 Langkah — CLI RouterOS v7

```routeros
# 1. IP loopback /32 pada interface bawaan 'lo'
/ip address add address=10.255.255.1/32 interface=lo comment="Loopback-CCR-Core"

# 2. Sub-interface VLAN 1714 di atas port fisik ether1
/interface vlan add name=vlan1714-idc vlan-id=1714 interface=ether1

# 3. IP point-to-point /30 menuju IDC
/ip address add address=10.17.14.2/30 interface=vlan1714-idc comment="P2P-OSPF-BGP-IDC"

# 4. Verifikasi
/ip address print
```

**Bedah parameter**

| Parameter | Arti |
|---|---|
| `10.255.255.1/32` | Netmask `255.255.255.255`: IP hanya milik router ini, tanpa alamat network/broadcast |
| `vlan-id=1714 interface=ether1` | Paket dibungkus tag 802.1Q `1714` sebelum keluar lewat `ether1` |
| `10.17.14.2/30` | `/30` = tepat 2 host: `.1` sisi IDC dan `.2` sisi CCR — ideal untuk P2P |

## 2.4 Verifikasi

| Pemeriksaan | Hasil yang diharapkan |
|---|---|
| **Interfaces** | `lo` dan `vlan1714-idc` berstatus **R** (Running) |
| **IP › Addresses** | `10.255.255.1/32` pada `lo`, `10.17.14.2/30` pada `vlan1714-idc` |

![Interfaces lo dan vlan1714-idc Running](../images/screenshot/03-interfaces-lo-vlan1714.jpg)

![IP Addresses CCR](../images/screenshot/04-ip-addresses-ccr.png)
