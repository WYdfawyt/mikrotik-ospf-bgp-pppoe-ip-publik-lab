# 01 · Topologi, Rencana IP & Pemasangan Fisik

## 1.1 Alur jaringan end-to-end

Lab mensimulasikan interkoneksi **Datacenter Bogor (IDC)** → **CCR2004-CORE** → **POP Nangrang (RB450Gx4)** → **pelanggan PPPoE**. Logikanya terbagi dua wilayah yang bertemu di CCR2004-CORE:

| Wilayah | Batas | Protokol | Fungsi |
|---|---|---|---|
| **Eksternal** (ke IDC) | AS 65001 ↔ AS 65000, trunk **VLAN 1714** | **eBGP** | Iklankan blok IP publik ke internet, terima default route `0.0.0.0/0` |
| **Internal** (backbone) | CCR ↔ POP lewat **VLAN 20**, Area `0.0.0.0` | **OSPFv2** | Tukar loopback tiap router dan rute host `/32` pelanggan |

![Arsitektur end-to-end](../images/diagram/arsitektur-end-to-end.png)

## 1.2 Rencana IP, VLAN & ASN

Bakukan tabel ini **sebelum** menyentuh WinBox agar tidak ada konflik alamat.

| Segmen / fungsi | Perangkat | Interface | Alamat IP / ASN | Keterangan |
|---|---|---|---|---|
| Loopback Core | CCR2004-CORE | `lo` | `10.255.255.1/32` | Router ID OSPF & BGP |
| Loopback POP | RB450Gx4-DISTRIB | `lo` | `10.255.255.2/32` | Router ID OSPF POP & gateway unnumbered PPPoE |
| Uplink IDC Bogor | CCR2004-CORE | `vlan1714-idc` (ether1) | `10.17.14.2/30` | P2P eBGP & OSPF (lawan `10.17.14.1/30`) |
| Link distribusi | CCR2004-CORE | `vlan20-distrib` (ether1) | `10.10.10.1/30` | P2P OSPF menuju POP |
| Link distribusi | RB450Gx4-DISTRIB | `vlan20-distrib` (ether1) | `10.10.10.2/30` | P2P OSPF menuju Core |
| WAN lab / internet | CCR2004-CORE | `vlan10-wan` (ether1) | `192.168.4.19/24` | Internet lab & endpoint VPN L2TP/IPsec |
| Klien privat | RB450Gx4-DISTRIB | PPPoE server (ether2) | `172.16.10.0/24` | Pelanggan reguler (memakai NAT) |
| **Blok IP publik** | CCR & POP | blackhole & pool | `203.0.113.0/24` | Diiklankan eBGP; pool POP `.10`–`.50` |
| **Autonomous System** | CCR vs IDC | BGP instance & peer | `65001` ↔ `65000` | Local AS perusahaan ↔ Remote AS IDC |

## 1.3 Pemasangan fisik

Pengujian memakai perangkat **fisik** (bukan emulator), sehingga negosiasi link dan latensi mencerminkan kondisi lapangan.

- **CCR2004-CORE:** port tembaga `ether1` (MGMT/BOOT) → kabel UTP Cat6 → `ETH1` RB450Gx4. Trunk ini membawa VLAN 20 (distribusi) dan VLAN 1714 (IDC).
- **RB450Gx4-DISTRIB:** `ETH1` = trunk ke Core, `ETH5` = uplink ONT lab, `ETH2` = port akses pelanggan PPPoE ke laptop uji.

![Pengkabelan fisik lab](../images/foto/pengkabelan-lab.jpg)

## 1.4 Kesiapan akses manajemen jarak jauh (VPN L2TP/IPsec)

Sebelum menyentuh routing inti, VPN L2TP/IPsec sudah aktif di CCR2004-CORE (dasar-nya di [repo lab dasar](https://github.com/WYdfawyt/mikrotik-isp-vlan-pppoe-l2tp-lab)). Dengan itu engineer bisa memantau dan memperbaiki **CCR2004-CORE** maupun **RB450Gx4-DISTRIB (`10.10.10.2`)** dari luar jaringan lokal secara terenkripsi.

> [!IMPORTANT]
> Terowongan L2TP bekerja di **Layer 3**. Akses WinBox ke router di balik VPN **wajib memakai IP** (`10.10.10.2`), bukan MAC Layer 2 dari tab *Neighbors*.

| Terowongan `<l2tp-basa>` aktif (DR) | WinBox ke RB450Gx4 via `10.10.10.2` |
|---|---|
| ![](../images/screenshot/01-vpn-l2tp-basa-aktif.png) | ![](../images/screenshot/02-winbox-rb450-via-ip-10.10.10.2.png) |
