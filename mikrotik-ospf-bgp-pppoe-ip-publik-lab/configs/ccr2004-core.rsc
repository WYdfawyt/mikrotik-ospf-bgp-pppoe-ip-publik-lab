# =====================================================================
#  CCR2004-CORE  —  MikroTik CCR2004-1G-12S+2XS  (RouterOS 7.24.x)
#  Peran : Core Router · OSPFv2 backbone · eBGP ke IDC Datacenter Bogor
#  Modul : OSPF + eBGP + Unnumbered PPPoE IP Publik (Bogor – Nangrang)
# ---------------------------------------------------------------------
#  PRASYARAT (dikerjakan di lab sebelumnya, BUKAN bagian skrip ini):
#   - vlan10-wan (DHCP/WAN) dan vlan20-distrib 10.10.10.1/30 sudah ada
#   - trunk ether1 CCR <-> ETH1 RB450Gx4 sudah menyala
#   Lihat repo: mikrotik-isp-vlan-pppoe-l2tp-lab
#
#  CARA PAKAI: tempel per TAHAP (bukan sekaligus) dan cek verifikasinya.
#  Perintah 'add' bersifat menambah — jalankan SEKALI per tahap.
#  Ganti 5 parameter lab ke produksi: lihat docs/07-blueprint-produksi.md
# =====================================================================

# --- TAHAP 1 : LOOPBACK & VLAN 1714 ---------------------------------
/ip address add address=10.255.255.1/32 interface=lo comment="Loopback-CCR-Core"
/interface vlan add name=vlan1714-idc vlan-id=1714 interface=ether1
/ip address add address=10.17.14.2/30 interface=vlan1714-idc comment="P2P-OSPF-BGP-IDC"

# --- TAHAP 2 : OSPFv2 BACKBONE --------------------------------------
/routing ospf instance add name=ospf-core version=2 router-id=10.255.255.1
/routing ospf area add name=backbone instance=ospf-core area-id=0.0.0.0
/routing ospf interface-template add interfaces=lo area=backbone passive=yes
/routing ospf interface-template add interfaces=vlan1714-idc area=backbone type=ptp
/routing ospf interface-template add interfaces=vlan20-distrib area=backbone type=ptp

# --- TAHAP 3 : BLACKHOLE, ROUTING FILTER & eBGP ---------------------
/ip route add dst-address=203.0.113.0/24 type=blackhole comment="Blok-IP-Publik-BGP"
/ip firewall address-list add list=bgp-networks address=203.0.113.0/24 comment="Prefix-Advertise-IDC"

# Hapus dulu filter lama dengan chain yang sama agar tidak dobel (kendala #4 modul)
/routing filter rule remove [find where chain="bgp-out-idc"]
/routing filter rule remove [find where chain="bgp-in-idc"]
/routing filter rule add chain=bgp-out-idc rule="if (dst == 203.0.113.0/24) { accept; } else { reject; }"
/routing filter rule add chain=bgp-in-idc  rule="if (dst == 0.0.0.0/0) { accept; } else { reject; }"

# BGP Instance WAJIB dibuat lebih dulu pada RouterOS 7.24+
/routing bgp instance add name=bgp-core as=65001 router-id=10.255.255.1
/routing bgp connection add name=eBGP-to-IDC instance=bgp-core \
    remote.address=10.17.14.1 remote.as=65000 local.role=ebgp afi=ip \
    connect=yes listen=yes input.filter=bgp-in-idc \
    output.filter-chain=bgp-out-idc output.network=bgp-networks

# --- OPSIONAL (Bab 5 modul): pengecualian NAT untuk blok IP publik ---
# Jika ada rule masquerade yang mencakup trafik blok publik, kecualikan:
# /ip firewall nat set [find where chain=srcnat action=masquerade] src-address=!203.0.113.0/24

# --- VERIFIKASI (jalankan manual) ------------------------------------
# /ip address print
# /routing ospf neighbor print            -> state=Full (setelah POP aktif)
# /ip route print                          -> 10.255.255.2/32 DAo ; 203.0.113.0/24 blackhole
# /routing bgp connection print detail
# /routing bgp advertisements print        -> hanya 203.0.113.0/24 (setelah kabel IDC)
