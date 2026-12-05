# 05 · Tahap 4 — Delivery IP Publik via Unnumbered PPPoE ke POP Nangrang

> **Tujuan:** pelanggan PPPoE di POP Nangrang mendapat **IP publik murni** (`/32`) tanpa NAT, dan paket internet menuju IP itu dibelokkan ke POP.

## 5.1 Konsep & analogi

| Mekanisme | Penjelasan |
|---|---|
| **Longest Prefix Match** *(kantor pos pusat vs alamat rumah)* | Tabel Core punya `203.0.113.0/24` → blackhole (256 alamat). Saat `client-publik` konek dan mendapat `203.0.113.50/32`, POP menyuntikkan rute host `/32` ke OSPF. Router selalu memilih prefix **terpanjang** (`/32` lebih spesifik dari `/24`), sehingga paket ke `203.0.113.50` dibelokkan ke POP (`10.10.10.2`), sedangkan tetangganya yang belum dipakai (mis. `.51`) tetap jatuh ke blackhole. |
| **Unnumbered PPPoE** *(hemat 100 % IP publik)* | Dengan subnet `/30` per pelanggan, 1 pelanggan menghabiskan 4 IP (network, gateway, broadcast, klien) → **75 % terbuang**. Pada unnumbered, *Local Address* di PPP Profile diisi **loopback privat POP** (`10.255.255.2`) dan *Remote Address* diisi **rentang IP publik**. Seluruh pool terpakai pelanggan. |

![Longest Prefix Match & unnumbered PPPoE](../images/analogi/04-longest-prefix-unnumbered.png)

![Alur paket tanpa double-NAT](../images/diagram/alur-paket-tanpa-double-nat.png)

## 5.2 Langkah — WinBox (RB450Gx4-DISTRIB)

Tidak perlu membuat server PPPoE baru: pakai server di `ether2` yang sudah berjalan dan tambahkan profil + akun khusus.

| # | Langkah | Menu | Isi |
|---|---|---|---|
| 1 | IP Pool publik | IP › Pool › New | Name `pool-publik`, Addresses `203.0.113.10-203.0.113.50` |
| 2 | PPP Profile unnumbered | PPP › Profiles › New | Name `profile-ip-publik`, **Local Address `10.255.255.2`**, Remote Address `pool-publik`, DNS `8.8.8.8`,`1.1.1.1` |
| 3 | Akun pelanggan | PPP › Secrets › New | Name `client-publik`, Password `123`, Service `pppoe`, Profile `profile-ip-publik` |
| 4 | Filter OSPF keluar | Routing › Filters › Rule › New | Chain `ospf-out-pop`, Rule `if (dst in 203.0.113.0/24 && dst-len == 32) { accept; } else { reject; }` |
| 5 | Redistribute | Routing › OSPF › Instances › `ospf-pop` | ✔ Redistribute **connected**, Out Filter Chain `ospf-out-pop` |

> [!TIP]
> **IP publik statis tetap** untuk satu pelanggan: isi *Remote Address* di secret langsung dengan satu IP (mis. `203.0.113.10`). Jika dikosongkan, router mengambil IP dari `pool-publik`.

Filter pada langkah 4 penting: POP hanya mengirim host `/32` dari blok publik ke Core, **tanpa membocorkan** rute privat lokal POP (`172.16.10.0/24`).

## 5.3 Langkah — CLI

```routeros
# 1. IP pool publik
/ip pool add name=pool-publik ranges=203.0.113.10-203.0.113.50

# 2. PPP profile: Local Address = loopback POP (unnumbered)
/ppp profile add name=profile-ip-publik local-address=10.255.255.2 \
    remote-address=pool-publik dns-server=8.8.8.8,1.1.1.1

# 3. Akun pelanggan
/ppp secret add name=client-publik password=123 service=pppoe profile=profile-ip-publik

# 4. Filter OSPF: hanya host /32 dari blok publik
/routing filter rule add chain=ospf-out-pop \
    rule="if (dst in 203.0.113.0/24 && dst-len == 32) { accept; } else { reject; }"

# 5. Redistribute connected ke OSPF dengan filter di atas
/routing ospf instance set [find name="ospf-pop"] redistribute=connected out-filter-chain=ospf-out-pop
```

> [!WARNING]
> **Aturan wajib firewall NAT — No-NAT untuk blok IP publik.** Periksa **IP › Firewall › NAT** di CCR2004-CORE dan RB450Gx4-DISTRIB. Rule `masquerade` ke internet **tidak boleh** mencakup `203.0.113.0/24`; tambahkan `src-address=!203.0.113.0/24` atau batasi hanya untuk segmen privat (`172.16.10.0/24`). Jika tidak, IP publik pelanggan tampil sebagai IP router di internet ([troubleshooting #6](06-troubleshooting.md)).

## 5.4 Sisi klien — Windows 11 dial-up PPPoE

1. Tekan `Win + R` → `ncpa.cpl` → klik kanan **Broadband Connection** → **Properties**.
2. Tab **Security** → pilih **Allow these protocols** → centang **PAP**, **CHAP**, dan **MS-CHAP v2** → OK.
3. **Settings › Network & internet › Dial-up** → **Connect** → User name `client-publik`, Password `123`.

![Pengaturan Security Windows 11](../images/screenshot/14-windows-security-pap-chap-mschapv2.png)

## 5.5 Verifikasi akhir — lima bukti

| # | Bukti | Gambar |
|---|---|---|
| 1 | **RB450 › PPP › Active Connections:** `client-publik` memegang `203.0.113.50` | ![](../images/screenshot/15-ppp-active-client-publik.png) |
| 2 | **RB450 › IP › Routes:** rute host `203.0.113.50/32` flag **DAC** ke `<pppoe-client-publik>` | ![](../images/screenshot/16-routes-pop-host-32-dac.png) |
| 3 | **CMD Windows `ipconfig`:** `IPv4 203.0.113.50`, mask `255.255.255.255` (/32) | ![](../images/screenshot/17-ipconfig-203.0.113.50.png) |
| 4 | **CMD Windows `tracert 10.255.255.1`:** `10.255.255.2` → `10.255.255.1`, **2 hop**, < 1 ms | ![](../images/screenshot/18-tracert-loopback-core.png) |
| 5 | **CCR › IP › Routes:** rute otomatis `203.0.113.50/32` flag **DAo** via `10.10.10.2%vlan20-distrib`, tepat di bawah blackhole `/24` | ![](../images/screenshot/19-routes-ccr-host-32-dao.png) |
