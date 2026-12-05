# 03 · Tahap 2 — Routing Dinamis OSPFv2 pada RouterOS v7

> **Tujuan:** CCR2004-CORE dan POP Nangrang saling mengenal loopback masing-masing dan (nanti) rute host pelanggan secara otomatis.

## 3.1 Arsitektur OSPF di RouterOS v7 — analogi "GPS internal"

OSPF adalah IGP *link-state*: setiap persimpangan (router) saling bertukar peta terbaru, sehingga bila ada jalan baru atau jalan putus, semua router langsung tahu jalur tercepat tanpa campur tangan manusia.

Di RouterOS v7 menu lama **Networks** dihapus dan diganti **Interface Templates**. Susun berurutan:

| Komponen | Analogi | Isi |
|---|---|---|
| **1. Instance** | Mesin GPS & nomor KTP | Versi `2` (IPv4) dan **Router ID = IP loopback** `/32` |
| **2. Area Backbone** | Wilayah peta utama | Nama `backbone`, Area ID **`0.0.0.0`** |
| **3. Interface Templates** | Aturan tiap pintu | Interface mana yang berbicara OSPF + perilakunya (`ptp` / `passive`) |

![Arsitektur OSPF v7](../images/analogi/02-arsitektur-ospf-v7.png)

## 3.2 Mengapa `type=ptp` dan `passive=yes`?

| Parameter | Alasan |
|---|---|
| **`type=ptp`** pada jalur VLAN | Default OSPF memperlakukan interface sebagai *broadcast*, sehingga ada pemilihan DR/BDR yang bisa memakan waktu hingga ±40 detik. Di terowongan VLAN hanya ada **dua** router, jadi `ptp` melewati pemilihan itu dan langsung membentuk **Full adjacency** dalam hitungan detik. |
| **`passive=yes`** pada `lo` | `lo` adalah interface virtual — tidak ada router lawan. Passive berarti: *umumkan IP `10.255.255.x/32` ke tetangga, tetapi jangan kirim paket Hello ke dalam `lo`.* |

## 3.3 CCR2004-CORE

**WinBox**

1. **Routing › OSPF › Instances › New:** Name `ospf-core`, Version `2`, Router ID `10.255.255.1`.
2. **Areas › New:** Name `backbone`, Instance `ospf-core`, Area ID `0.0.0.0`.
3. **Interface Templates › New** (3 kali): `lo` + passive · `vlan1714-idc` + `ptp` · `vlan20-distrib` + `ptp` (semua Area `backbone`).

**CLI**

```routeros
/routing ospf instance add name=ospf-core version=2 router-id=10.255.255.1
/routing ospf area add name=backbone instance=ospf-core area-id=0.0.0.0
/routing ospf interface-template add interfaces=lo area=backbone passive=yes
/routing ospf interface-template add interfaces=vlan1714-idc area=backbone type=ptp
/routing ospf interface-template add interfaces=vlan20-distrib area=backbone type=ptp
```

## 3.4 RB450Gx4-DISTRIB (POP Nangrang)

**WinBox**

1. **IP › Addresses › New:** `10.255.255.2/32` pada `lo`, Comment `Loopback-POP-Nangrang`.
2. **Routing › OSPF › Instances:** Name `ospf-pop`, Version `2`, Router ID `10.255.255.2`; **Areas:** `backbone`, Instance `ospf-pop`, `0.0.0.0`.
3. **Interface Templates:** `lo` + passive · `vlan20-distrib` + `ptp`.

**CLI**

```routeros
/ip address add address=10.255.255.2/32 interface=lo comment="Loopback-POP-Nangrang"
/routing ospf instance add name=ospf-pop version=2 router-id=10.255.255.2
/routing ospf area add name=backbone instance=ospf-pop area-id=0.0.0.0
/routing ospf interface-template add interfaces=lo area=backbone passive=yes
/routing ospf interface-template add interfaces=vlan20-distrib area=backbone type=ptp
```

## 3.5 Verifikasi — empat indikator

| # | Indikator | Hasil yang diharapkan |
|---|---|---|
| 1 | **Routing › OSPF › Neighbors** (CCR) | Tetangga `10.10.10.2` berstatus **Full** |
| 2 | **Routing › OSPF › Interfaces** (CCR) | `lo` passive, `vlan20-distrib` & `vlan1714-idc` `ptp` |
| 3 | **IP › Routes** (CCR) | Muncul `10.255.255.2/32` flag **DAo**, distance **110** |
| 4 | `ping 10.255.255.2` dari CCR | 0 % packet loss (rata-rata ± 259 µs) |

![OSPF Neighbors Full](../images/screenshot/05-ospf-neighbors-full.png)

![OSPF Interfaces](../images/screenshot/06-ospf-interfaces.png)

| Rute `DAo` ke loopback POP | Ping loopback POP |
|---|---|
| ![](../images/screenshot/07-routes-ospf-loopback-pop-dao.png) | ![](../images/screenshot/08-ping-loopback-pop.png) |
