# 06 · Troubleshooting Lapangan — 6 Kendala Nyata

Enam skenario berikut ditemukan saat praktikum. Memahami akar masalahnya mempercepat MTTR saat deployment.

| # | Gejala | Akar masalah | Penyelesaian terverifikasi |
|---|---|---|---|
| 1 | **CCR2004 tidak muncul di WinBox Neighbors** saat laptop di `ETH2` RB450Gx4 | `ETH2` adalah port akses PPPoE yang terisolasi dari `bridge-trunk` (`ETH1` & `ETH5`), sehingga broadcast MAC Discovery (Layer 2) dari CCR tidak melewati `ETH2` | Setelah dial PPPoE aktif, isi **Connect to** dengan IP Layer 3 (`10.10.10.1` atau `10.255.255.1`); atau hubungkan laptop ke jaringan trunk / Wi-Fi ONT untuk akses Layer 2 |
| 2 | **Dial-up Windows gagal:** *user name/password or authentication protocol not permitted* | Tab Security adapter dial-up belum mengizinkan CHAP/MS-CHAPv2, **atau** akun yang dimasukkan tertukar dengan akun VPN L2TP | `ncpa.cpl` › Properties › Security › *Allow these protocols* › centang PAP, CHAP, MS-CHAP v2; dial dengan akun dari **PPP › Secrets** |
| 3 | **Peringatan merah `unknown` pada kolom Instance** saat membuat BGP Connection (RouterOS 7.24.1) | v7.24+ mewajibkan **BGP Instance** dibuat lebih dulu | Buat dulu di **Routing › BGP › Instances** (Name, AS, Router ID loopback), lalu pilih instance itu di BGP Connection |
| 4 | **Aturan ganda** di Routing › Filters › Rule | `/routing filter rule add` selalu menambah baris baru (mis. `#0`–`#3`) | Cek tab Rule setelah konfigurasi dan hapus duplikat hingga tiap chain hanya 1 aturan (skrip `.rsc` di repo ini sudah menghapus chain lama sebelum menambah) |
| 5 | **Routing › BGP › Sessions kosong (0)** setelah Connection dibuat | Sesi baru tampil setelah TCP port 179 berkomunikasi; kabel `vlan1714` belum tersambung ke IDC | Verifikasi dengan `/routing bgp connection print detail`; begitu kabel tersambung status Sessions otomatis menjadi **established** |
| 6 | **Pelanggan mendapat `203.0.113.x`, tetapi WhatIsMyIP menampilkan IP router** | Rule NAT `masquerade` di POP atau Core masih mencakup blok publik | Tambah pengecualian `Src. Address: !203.0.113.0/24` atau batasi masquerade hanya untuk segmen privat (`172.16.10.0/24`) |

## Tiga perintah diagnostik wajib

```routeros
# 1. Tabel routing aktif
/ip route print
#   rute loopback lawan & rute /32 pelanggan  -> flag DAo
#   blok publik /24 (blackhole)               -> flag AS / ASb

# 2. Tetangga OSPF
/routing ospf neighbor print
#   state harus 'Full'. Tertahan di Init/ExStart -> cek MTU (1500) dan VLAN ID di kedua ujung

# 3. Iklan prefix BGP ke IDC (setelah kabel IDC tersambung)
/routing bgp advertisements print
#   pastikan hanya blok publik kita yang dikirim ke AS 65000
```

## Bagan keputusan singkat

```mermaid
flowchart TD
    A["Klien PPPoE tidak dapat IP publik"] --> B{"Dial berhasil?"}
    B -- "Tidak" --> C["Cek Security Windows (#2)<br/>dan akun di PPP Secrets"]
    B -- "Ya" --> D{"Rute /32 muncul di Core (DAo)?"}
    D -- "Tidak" --> E["Cek OSPF Full, redistribute connected,<br/>dan filter ospf-out-pop"]
    D -- "Ya" --> F{"IP di internet = IP router?"}
    F -- "Ya" --> G["Perbaiki NAT: kecualikan 203.0.113.0/24 (#6)"]
    F -- "Tidak" --> H["Cek BGP established & iklan prefix (#5)"]
```
