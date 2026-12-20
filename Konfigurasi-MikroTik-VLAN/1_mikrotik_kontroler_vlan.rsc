# =====================================================================
#  1. MIKROTIK KONTROLER VLAN & KANTOR ADMIN (ROUTER 1 - CORE)
#
#  Topologi:
#    MiFi Telkomsel Orbit (ISP) ---> ether1 (WAN / DHCP Client)
#    ether2 (TRUNK VLAN 10 & 20) ---> Switch Pasif Port 1
#    wlan1 ("WIFI_ADMIN_APB") + ether3-5 ---> Jaringan Kantor Admin & Server
#
#  Skema 3 Kelas IP Berbeda (Anti-Bentrok dengan Orbit 192.168.8.0/24):
#    - Kantor Admin / Kontroler : 192.168.30.0/24 (GW: 192.168.30.1)
#        * Server APB (Laptop)  : 192.168.30.10   (Static Lease)
#        * SSID Admin           : WIFI_ADMIN_APB  (Pass: AdminAPB123)
#    - Pos Satpam (VLAN 20)     : 172.16.20.0/24  (GW: 172.16.20.1)
#        * SSID Satpam          : WIFI_POS_SATPAM (Pass: PasswordAPB123)
#    - Warga (VLAN 10)          : 10.10.10.0/24   (GW: 10.10.10.1)
#        * SSID Warga           : WIFI_WARGA_APB  (Pass: PasswordAPB123)
# =====================================================================

/system identity set name="MikroTik-1-Kontroler-Admin"

# ---------------------------------------------------------------------
# 1. WAN dari MiFi Telkomsel Orbit (ether1)
# ---------------------------------------------------------------------
/ip dhcp-client
add interface=ether1 disabled=no use-peer-dns=yes use-peer-ntp=yes add-default-route=yes comment="WAN Telkomsel Orbit (ISP)"

# ---------------------------------------------------------------------
# 2. JARINGAN KANTOR ADMIN & SERVER APB (192.168.30.0/24)
# ---------------------------------------------------------------------
/interface bridge
add name=bridge-admin comment="Bridge Kantor Admin & Server APB"

/interface bridge port
add bridge=bridge-admin interface=ether3 comment="Port LAN Server APB (192.168.30.10)"
:if ([:len [/interface find name="ether4"]] > 0) do={ /interface bridge port add bridge=bridge-admin interface=ether4 comment="PC Kantor Admin" }
:if ([:len [/interface find name="ether5"]] > 0) do={ /interface bridge port add bridge=bridge-admin interface=ether5 comment="Cadangan Kantor Admin" }

# Wi-Fi SSID Kantor Admin (langsung dari MikroTik Kontroler, otomatis dilewati jika tidak ada wlan1)
:if ([:len [/interface find name="wlan1"]] > 0) do={
    /interface wireless security-profiles add name=sec-admin mode=dynamic-keys authentication-types=wpa2-psk unicast-ciphers=aes-ccm group-ciphers=aes-ccm wpa2-pre-shared-key="AdminAPB123" comment="Keamanan WiFi Admin"
    /interface wireless set [ find default-name=wlan1 ] ssid="WIFI_ADMIN_APB" mode=ap-bridge band=2ghz-b/g/n channel-width=20mhz frequency=auto security-profile=sec-admin disabled=no comment="SSID Kantor Admin"
    /interface bridge port add bridge=bridge-admin interface=wlan1 comment="WiFi Kantor Admin"
}

# ---------------------------------------------------------------------
# 3. TRUNK VLAN 10 (WARGA) & VLAN 20 (SATPAM) DI ETHER2 ---> SWITCH PORT 1
# ---------------------------------------------------------------------
/interface vlan
add name=vlan10-warga  vlan-id=10 interface=ether2 comment="VLAN 10 Warga (10.10.10.0/24)"
add name=vlan20-satpam vlan-id=20 interface=ether2 comment="VLAN 20 Pos Satpam (172.16.20.0/24)"

# ---------------------------------------------------------------------
# 4. IP ADDRESS GATEWAY (3 KELAS IP BERBEDA)
# ---------------------------------------------------------------------
/ip address
add address=192.168.30.1/24 interface=bridge-admin  comment="Gateway Kantor Admin & Server"
add address=172.16.20.1/24  interface=vlan20-satpam comment="Gateway VLAN 20 Pos Satpam"
add address=10.10.10.1/24   interface=vlan10-warga  comment="Gateway VLAN 10 Warga"

# ---------------------------------------------------------------------
# 5. IP POOL & DHCP SERVER UNTUK MASING-MASING ZONA
# ---------------------------------------------------------------------
/ip pool
add name=pool-admin  ranges=192.168.30.50-192.168.30.200
add name=pool-satpam ranges=172.16.20.50-172.16.20.200
add name=pool-warga  ranges=10.10.10.50-10.10.10.200

/ip dhcp-server
add name=dhcp-admin  interface=bridge-admin  address-pool=pool-admin  lease-time=1d disabled=no
add name=dhcp-satpam interface=vlan20-satpam address-pool=pool-satpam lease-time=1d disabled=no
add name=dhcp-warga  interface=vlan10-warga  address-pool=pool-warga  lease-time=1d disabled=no

/ip dhcp-server network
add address=192.168.30.0/24 gateway=192.168.30.1 dns-server=192.168.30.1,8.8.8.8 comment="Net Kantor Admin"
add address=172.16.20.0/24  gateway=172.16.20.1  dns-server=172.16.20.1,8.8.8.8  comment="Net VLAN 20 Pos Satpam"
add address=10.10.10.0/24   gateway=10.10.10.1   dns-server=10.10.10.1,8.8.8.8   comment="Net VLAN 10 Warga"

# Reservasi IP Statis untuk Laptop/PC Server APB di Kantor Admin (192.168.30.10)
# Setelah Laptop Server konek ke WIFI_ADMIN_APB / ether3, klik kanan di IP > DHCP Server > Leases > Make Static -> 192.168.30.10
/ip dhcp-server lease
add address=192.168.30.10 mac-address=00:00:00:00:00:00 server=dhcp-admin comment="Server Website & WebSocket APB (Port 12212)" disabled=yes

# ---------------------------------------------------------------------
# 6. DNS & NAT INTERNET (MASQUERADE KE TELKOMSEL ORBIT)
# ---------------------------------------------------------------------
/ip dns set allow-remote-requests=yes servers=8.8.8.8,1.1.1.1
/ip firewall nat
add chain=srcnat out-interface=ether1 action=masquerade comment="NAT Internet ke MiFi Telkomsel Orbit"

# ---------------------------------------------------------------------
# 7. FIREWALL RULES (KEAMANAN ANTAR VLAN & PEMBATASAN WEBSITE MONITORING)
#
#    Ringkasan Kebijakan:
#      1. KANTOR ADMIN (192.168.30.0/24) : Akses PENUH ke Server Monitoring, Router, & Internet.
#      2. POS SATPAM   (172.16.20.0/24)  : BISA akses Website Monitoring & WS Server (192.168.30.10:12212) + Internet.
#                                          TIDAK BISA akses PC lain di Admin atau jaringan Warga.
#      3. WARGA        (10.10.10.0/24)   : TIDAK BISA akses Website Monitoring (diblokir L7 403 di server.js,
#                                          dan bisa diblokir L3 di MikroTik jika tidak pakai WS lokal),
#                                          TIDAK BISA akses Satpam (172.16.20.0/24), PC Admin, atau WinBox Router.
# ---------------------------------------------------------------------
/ip firewall filter

# --- A. Proteksi Akses Router (Chain INPUT): Hanya Kantor Admin yang boleh buka WinBox/WebFig/SSH ---
add chain=input connection-state=established,related action=accept comment="Izinkan balasan koneksi router"
add chain=input src-address=192.168.30.0/24 action=accept comment="ADMIN: Akses penuh manajemen MikroTik"
add chain=input protocol=udp dst-port=53,67,68 action=accept comment="Izinkan DNS & DHCP untuk Satpam & Warga"
add chain=input protocol=tcp dst-port=53 action=accept comment="Izinkan DNS TCP untuk Satpam & Warga"
add chain=input protocol=icmp action=accept comment="Izinkan Ping ke Gateway"
add chain=input src-address=10.10.10.0/24 action=drop comment="BLOKIR Warga mengakses WinBox/WebFig/SSH Router"
add chain=input src-address=172.16.20.0/24 action=drop comment="BLOKIR Satpam mengakses WinBox/WebFig/SSH Router"

# --- B. Kontrol Lalu Lintas Antar-VLAN (Chain FORWARD) ---
add chain=forward connection-state=established,related action=accept comment="Izinkan koneksi balik antar VLAN"

# 1. KANTOR ADMIN (192.168.30.0/24) -> Bebas akses ke mana saja (Server, Satpam, Warga, Internet)
add chain=forward src-address=192.168.30.0/24 action=accept comment="ADMIN: Akses penuh Website Server, VLAN 10, VLAN 20 & Internet"

# 2. POS SATPAM (172.16.20.0/24) -> BISA akses Website Monitoring & WebSocket Server (192.168.30.10:12212)
add chain=forward src-address=172.16.20.0/24 dst-address=192.168.30.10 protocol=tcp dst-port=12212 action=accept comment="SATPAM: Izinkan akses Website Monitoring & WS Server (192.168.30.10:12212)"
add chain=forward src-address=172.16.20.0/24 dst-address=192.168.30.10 protocol=udp dst-port=12212 action=accept comment="SATPAM: Izinkan UDP Discovery Server APB"
add chain=forward src-address=172.16.20.0/24 dst-address=192.168.30.0/24 action=drop comment="SATPAM: Blokir akses ke perangkat lain di Kantor Admin"
add chain=forward src-address=172.16.20.0/24 dst-address=10.10.10.0/24 action=drop comment="SATPAM: Blokir akses langsung ke perangkat Warga"

# 3. WARGA (10.10.10.0/24) -> TIDAK BISA akses Website Monitoring, Satpam, maupun Kantor Admin!
#    CATATAN PENTING:
#    - Baris di bawah mengizinkan jalur TCP/UDP 12212 ke 192.168.30.10 HANYA supaya ESP32 Warga (/node)
#      & Aplikasi Panik Warga (/api/mobile/panic, /warga/) tetap berfungsi tanpa internet.
#    - Website Monitoring (/, /pages/*, /satpam/*, /api/* admin) OTOMATIS DIBLOKIR (403 Forbidden)
#      oleh Server APB (server.js) untuk semua IP dari 10.10.10.0/24!
#    - Jika Anda ingin Warga diblokir TOTAL di level MikroTik (hanya kirim panik via Firebase Cloud),
#      cukup DISABLE 2 baris accept port 12212 di bawah ini.
add chain=forward src-address=10.10.10.0/24 dst-address=192.168.30.10 protocol=tcp dst-port=12212 action=accept comment="WARGA: Jalur Panic/ESP32 ke Server (Web Monitoring diblokir 403 oleh server.js)"
add chain=forward src-address=10.10.10.0/24 dst-address=192.168.30.10 protocol=udp dst-port=12212 action=accept comment="WARGA: Jalur UDP Discovery ESP32 ke Server"
add chain=forward src-address=10.10.10.0/24 dst-address=192.168.30.0/24 action=drop comment="WARGA: BLOKIR akses ke jaringan Kantor Admin & Server"
add chain=forward src-address=10.10.10.0/24 dst-address=172.16.20.0/24 action=drop comment="WARGA: BLOKIR akses ke jaringan Pos Satpam"

/log info message="=== MIKROTIK 1 (ADMIN 192.168.30.x | SATPAM 172.16.20.x | WARGA 10.10.10.x) SELESAI ==="
