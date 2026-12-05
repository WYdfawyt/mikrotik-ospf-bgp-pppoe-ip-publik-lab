# 08 · Catatan Review Teknis & Batasan

Halaman ini memisahkan **apa yang sudah terbukti di lab** dari **hal yang perlu dicek sebelum produksi**. Butir bertanda *(analisis)* adalah hasil telaah dokumen dan screenshot, bukan hasil uji di perangkat.

## 1. Cakupan verifikasi lab

| Area | Sudah dibuktikan di lab | Belum / menunggu lapangan |
|---|---|---|
| Loopback & VLAN 1714 | Interface Running, IP terpasang | Ping ke `10.17.14.1` (butuh router IDC) |
| OSPF Core ↔ POP | Neighbor Full, rute `DAo`, ping 0 % loss | — |
| eBGP | Instance, connection, filter terkonfigurasi | Sesi **established**, default route `DAb`, advertisements — butuh kabel IDC |
| PPPoE IP publik | `203.0.113.50/32` aktif, rute `/32` `DAc`/`DAo`, tracert 2 hop ke loopback Core | Akses internet memakai IP publik & cek IP di browser — butuh upstream IDC |

Tracert di lab menuju **loopback Core** (`10.255.255.1`), bukan ke internet; jadi yang terbukti adalah jalur POP → Core.

## 2. Default route DHCP lawan default route eBGP *(analisis)*

Pada tabel route CCR di screenshot ([07](../images/screenshot/07-routes-ospf-loopback-pop-dao.png), [19](../images/screenshot/19-routes-ccr-host-32-dao.png)) terlihat `0.0.0.0/0 via 192.168.4.1` berflag **DAd** dengan **distance 1** (dari DHCP client `vlan10-wan`). Default route hasil eBGP biasanya berdistance **20**, sehingga **kalah** dari rute DHCP itu. Akibatnya, jika sesi BGP nanti sudah *established* tetapi DHCP WAN lab masih aktif, trafik keluar bisa tetap lewat `vlan10-wan`, dan di sana kena `masquerade` ([#6](06-troubleshooting.md)).

**Saran:** di produksi, matikan *Add Default Route* pada DHCP client `vlan10-wan` (atau hapus WAN lab), atau pastikan default route dari IDC yang dipakai.

## 3. Prefix & ASN dokumentasi *(analisis)*

- `203.0.113.0/24` termasuk blok **dokumentasi (TEST-NET-3, RFC 5737)** — bagus untuk lab, tetapi tidak dapat dirutekan di internet. Ganti dengan prefix milik perusahaan.
- `65000` dan `65001` adalah **ASN privat** (RFC 6996). Untuk peering produksi, gunakan ASN resmi (APNIC/IDNIC) dan ASN upstream yang diberikan IDC.

## 4. OSPF ke arah IDC *(analisis)*

Skrip lab memasang interface template OSPF `ptp` pada `vlan1714-idc`. Pada screenshot [16](../images/screenshot/16-routes-pop-host-32-dac.png), POP mempelajari `10.17.14.0/30` lewat OSPF, artinya segmen P2P IDC ikut tersebar ke IGP. Di produksi, **konfirmasikan dengan tim IDC**: umumnya OSPF tidak dijalankan ke upstream, dan BGP cukup mengandalkan sesi eBGP langsung. Bila tidak diperlukan, hapus template `vlan1714-idc` atau jadikan `passive`.

## 5. Penguatan keamanan yang disarankan *(analisis)*

| Area | Saran |
|---|---|
| Sesi BGP | Pertimbangkan autentikasi sesi (TCP-MD5) dan batas jumlah prefix yang diterima, sesuai kebijakan IDC |
| Firewall router | Pasang aturan `input` yang membatasi akses manajemen (WinBox/SSH) dan BGP (TCP 179) hanya dari sumber yang diizinkan |
| PPP profile publik | `profile-ip-publik` belum memiliki *rate-limit*; tambahkan sesuai paket pelanggan |
| Autentikasi Windows | PAP mengirim kata sandi tanpa enkripsi; di lab diaktifkan demi kompatibilitas. Jika memungkinkan, pakai **MS-CHAP v2** saja |
| Kredensial | `client-publik / 123` hanya untuk lab — ganti di produksi |

## 6. Konsistensi nilai di dokumen

- IP WAN lab `vlan10-wan` pada modul ini `192.168.4.19/24` (di lab dasar sebelumnya `192.168.4.26`). Nilainya diberikan DHCP sehingga dapat berubah.
- Modul menyebut rute blackhole berflag `AS`/`ASb`; pada screenshot terlihat `AS`. Perbedaan penulisan flag tidak mengubah arti.
