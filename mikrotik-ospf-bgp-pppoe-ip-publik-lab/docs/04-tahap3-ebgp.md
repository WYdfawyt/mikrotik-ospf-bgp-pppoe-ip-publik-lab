# 04 · Tahap 3 — Interkoneksi eBGP, Blackhole Route & Routing Filter

> **Tujuan:** menghubungkan AS 65001 (perusahaan) dengan IDC Bogor (AS 65000) secara aman: iklankan blok publik, terima hanya default route.

## 4.1 Konsep & analogi — diplomasi antar-negara

OSPF adalah GPS **internal** satu perusahaan; **BGP** adalah protokol routing **antar-organisasi** yang menjadi tulang punggung internet. Sesi BGP antara dua ASN berbeda disebut **eBGP**. Di lab: perusahaan **AS 65001** ↔ IDC **AS 65000** lewat `vlan1714-idc`.

| Elemen | Analogi | Fungsi |
|---|---|---|
| **Rute blackhole `/24`** | Sertifikat kepemilikan & jaring pengaman loop | BGP tidak mengiklankan prefix yang belum ada di tabel routing. Karena blok `/24` nanti dipecah menjadi host `/32` di POP, buat satu rute `blackhole` untuk seluruh `203.0.113.0/24` di CCR. Fungsinya: **(1)** pemicu sah agar BGP mengiklankan `/24`, **(2)** membuang trafik ke IP publik yang belum dipakai sehingga tidak memantul (*routing loop*) antara CCR dan IDC. |
| **Filter `bgp-out-idc`** | Pos bea cukai keluar | Hanya meloloskan `203.0.113.0/24` — mencegah kebocoran rute privat (`10.x`, `192.168.x`) ke IDC. |
| **Filter `bgp-in-idc`** | Pos bea cukai masuk | Hanya menerima `0.0.0.0/0` — mencegah tabel internet global (>950.000 rute) membanjiri RAM router. |

![eBGP, blackhole, filter](../images/analogi/03-ebgp-blackhole-filter.png)

## 4.2 Empat pilar wajib (RouterOS v7.24+)

Urutan pembuatan harus benar agar tidak muncul peringatan *unknown instance*:

1. **Blackhole route** `203.0.113.0/24` (IP › Routes).
2. **Firewall Address List** `bgp-networks` berisi `203.0.113.0/24` (pengganti menu *BGP Networks* di v6).
3. **Routing Filter Rules** `bgp-out-idc` & `bgp-in-idc` (Routing › Filters).
4. **BGP Instance** `bgp-core` dahulu, **baru** BGP Connection `eBGP-to-IDC` yang mengacu ke instance itu.

## 4.3 Langkah — WinBox (CCR2004-CORE)

| # | Langkah | Menu | Isi |
|---|---|---|---|
| 1 | Blackhole | IP › Routes › New | Dst `203.0.113.0/24`, Type **blackhole**, Comment `Blok-IP-Publik-BGP` |
| 2 | Address list | IP › Firewall › Address Lists › New | Name `bgp-networks`, Address `203.0.113.0/24`, Comment `Prefix-Advertise-IDC` |
| 3 | Filter out | Routing › Filters › Rule › New | Chain `bgp-out-idc`, Rule `if (dst == 203.0.113.0/24) { accept; } else { reject; }` |
| 3b | Filter in | (sama) | Chain `bgp-in-idc`, Rule `if (dst == 0.0.0.0/0) { accept; } else { reject; }` |
| 4 | BGP Instance | Routing › BGP › Instances › New | Name `bgp-core`, AS `65001`, Router ID `10.255.255.1` |
| 5 | BGP Connection | Routing › BGP › Connections › New | Name `eBGP-to-IDC`, Instance `bgp-core`, Remote Address `10.17.14.1`, Remote AS `65000`, AFI `ip`, Local Role `ebgp`, ✔ Connect, ✔ Listen; tab **Filter**: Input Filter `bgp-in-idc`, Output Filter Chain `bgp-out-idc`, Output Network `bgp-networks` |

> [!WARNING]
> Pastikan setiap chain filter hanya **satu** aturan. Klik berulang atau mengulang perintah CLI membuat baris dobel (lihat [troubleshooting #4](06-troubleshooting.md)).

## 4.4 Langkah — CLI RouterOS v7

```routeros
# 1. Rute blackhole agar blok /24 aktif di tabel routing
/ip route add dst-address=203.0.113.0/24 type=blackhole comment="Blok-IP-Publik-BGP"

# 2. Address list untuk diiklankan BGP
/ip firewall address-list add list=bgp-networks address=203.0.113.0/24 comment="Prefix-Advertise-IDC"

# 3. Routing filter (kirim hanya blok publik kita, terima hanya default route)
/routing filter rule add chain=bgp-out-idc rule="if (dst == 203.0.113.0/24) { accept; } else { reject; }"
/routing filter rule add chain=bgp-in-idc  rule="if (dst == 0.0.0.0/0) { accept; } else { reject; }"

# 4. BGP Instance (wajib pada RouterOS 7.24+)
/routing bgp instance add name=bgp-core as=65001 router-id=10.255.255.1

# 5. Sesi eBGP ke IDC lengkap dengan filter input/output
/routing bgp connection add name=eBGP-to-IDC instance=bgp-core \
    remote.address=10.17.14.1 remote.as=65000 local.role=ebgp afi=ip \
    connect=yes listen=yes input.filter=bgp-in-idc \
    output.filter-chain=bgp-out-idc output.network=bgp-networks

# 6. Verifikasi
/routing bgp connection print detail
```

## 4.5 Verifikasi

| Bukti | Gambar |
|---|---|
| Rute `203.0.113.0/24` blackhole aktif (flag `AS`) | ![](../images/screenshot/09-route-blackhole-203.0.113.0-24.png) |
| Dua filter terpasang bersih tanpa duplikat | ![](../images/screenshot/10-routing-filter-rules.png) |
| BGP Instance `bgp-core` (Router ID `10.255.255.1`, AS `65001`) | ![](../images/screenshot/11-bgp-instance.png) |
| BGP Connection `eBGP-to-IDC` (AFI `ip`, Remote AS `65000`, role `ebgp`, Connect & Listen `yes`) | ![](../images/screenshot/12-bgp-connection.png) |
| `/routing bgp connection print detail` — filter & output network aktif | ![](../images/screenshot/13-cli-bgp-connection-detail.jpg) |

> [!NOTE]
> Tab **Routing › BGP › Sessions** akan kosong sampai kabel `vlan1714` tersambung ke router IDC dan TCP port 179 berkomunikasi. Setelah tersambung, status berubah menjadi **established** ([troubleshooting #5](06-troubleshooting.md)).
