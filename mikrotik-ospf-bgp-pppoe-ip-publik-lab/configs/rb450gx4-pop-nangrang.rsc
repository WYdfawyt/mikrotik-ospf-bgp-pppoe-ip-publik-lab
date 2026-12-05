# =====================================================================
#  RB450Gx4-DISTRIB  —  MikroTik RB450Gx4  (RouterOS 7.24.x long-term)
#  Peran : Router POP Nangrang · OSPFv2 · PPPoE Server IP Publik (unnumbered)
#  Modul : OSPF + eBGP + Unnumbered PPPoE IP Publik (Bogor – Nangrang)
# ---------------------------------------------------------------------
#  PRASYARAT (dari lab sebelumnya):
#   - bridge-trunk + VLAN filtering, vlan20-distrib 10.10.10.2/30
#   - default route via 10.10.10.1
#   - PPPoE Server sudah berjalan di ether2 (akun regular: profile-pppoe)
#   Lihat repo: mikrotik-isp-vlan-pppoe-l2tp-lab
#
#  CARA PAKAI: tempel per TAHAP, jalankan SEKALI, lalu cek verifikasinya.
#  PERHATIAN: kredensial 'client-publik / 123' adalah kredensial LAB.
# =====================================================================

:local pubUser "client-publik"
:local pubPass "123"

# --- TAHAP 2 : LOOPBACK POP & OSPFv2 --------------------------------
/ip address add address=10.255.255.2/32 interface=lo comment="Loopback-POP-Nangrang"
/routing ospf instance add name=ospf-pop version=2 router-id=10.255.255.2
/routing ospf area add name=backbone instance=ospf-pop area-id=0.0.0.0
/routing ospf interface-template add interfaces=lo area=backbone passive=yes
/routing ospf interface-template add interfaces=vlan20-distrib area=backbone type=ptp

# --- TAHAP 4 : UNNUMBERED PPPoE IP PUBLIK + REDISTRIBUTE /32 --------
# Pool IP publik untuk pelanggan
/ip pool add name=pool-publik ranges=203.0.113.10-203.0.113.50

# Local Address = loopback POP  ->  teknik "unnumbered": tidak ada IP publik terbuang untuk gateway
/ppp profile add name=profile-ip-publik local-address=10.255.255.2 \
    remote-address=pool-publik dns-server=8.8.8.8,1.1.1.1

/ppp secret add name=$pubUser password=$pubPass service=pppoe profile=profile-ip-publik

# Filter OSPF keluar: hanya host /32 dari blok publik (jangan bocorkan 172.16.10.0/24)
/routing filter rule remove [find where chain="ospf-out-pop"]
/routing filter rule add chain=ospf-out-pop \
    rule="if (dst in 203.0.113.0/24 && dst-len == 32) { accept; } else { reject; }"

# Redistribute connected (rute /32 pelanggan) ke OSPF dengan filter di atas
/routing ospf instance set [find where name="ospf-pop"] redistribute=connected out-filter-chain=ospf-out-pop

# --- OPSIONAL: IP publik statis tetap untuk satu pelanggan -----------
# /ppp secret set [find where name="client-publik"] remote-address=203.0.113.10

# --- VERIFIKASI (jalankan manual) ------------------------------------
# /routing ospf neighbor print            -> state=Full
# /ppp active print                        -> client-publik + 203.0.113.x
# /ip route print where dst-address~"203.0.113"   -> /32 flag DAC ke <pppoe-client-publik>
