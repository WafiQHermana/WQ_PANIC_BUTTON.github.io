# =====================================================================
#  2. MIKROTIK POS SATPAM (ROUTER 2 - ACCESS POINT / BRIDGE VLAN 20)
#  Koneksi : Switch Pasif Port 2 ---> ether1 (MikroTik Pos Satpam)
#  Wi-Fi   : SSID "WIFI_POS_SATPAM" / Password "PasswordAPB123"
#  Subnet  : 172.16.20.0/24 (otomatis DHCP dari MikroTik 1 Kontroler)
#  Akses   : BISA membuka Website Monitoring di http://192.168.30.10:12212/
# =====================================================================

/system identity set name="MikroTik-2-Pos-Satpam"

# 1. Buat Bridge untuk jaringan Pos Satpam (VLAN 20 -> 172.16.20.0/24)
/interface bridge add name=bridge-satpam comment="Bridge VLAN 20 Pos Satpam (172.16.20.0/24)"

# 2. PILIH MODE ETHER1 SESUAI JENIS SWITCH ANDA:
#    --- OPSI A (DEFAULT): Switch di tengah adalah SWITCH PASIF (UNMANAGED) ---
/interface vlan add name=vlan20-in vlan-id=20 interface=ether1 comment="Terima VLAN 20 dari Switch Pasif"
/interface bridge port add bridge=bridge-satpam interface=vlan20-in comment="Uplink VLAN 20"

#    --- OPSI B: Jika Switch adalah MANAGED SWITCH (Port 2 sudah Untagged/Access VLAN 20) ---
#    Hapus 2 baris Opsi A di atas, lalu aktifkan baris ini:
#    /interface bridge port add bridge=bridge-satpam interface=ether1 comment="Uplink Access VLAN 20"

# 3. Masukkan port LAN yang tersedia (ether2 s/d ether5) untuk PC/Monitor Pos Satpam ke Bridge VLAN 20
:if ([:len [/interface find name="ether2"]] > 0) do={ /interface bridge port add bridge=bridge-satpam interface=ether2 comment="PC Monitoring Pos Satpam" }
:if ([:len [/interface find name="ether3"]] > 0) do={ /interface bridge port add bridge=bridge-satpam interface=ether3 comment="Cadangan Pos Satpam" }
:if ([:len [/interface find name="ether4"]] > 0) do={ /interface bridge port add bridge=bridge-satpam interface=ether4 comment="Cadangan Pos Satpam" }
:if ([:len [/interface find name="ether5"]] > 0) do={ /interface bridge port add bridge=bridge-satpam interface=ether5 comment="Cadangan Pos Satpam" }

# 4. Wi-Fi SSID Pos Satpam (sesuai firmware ESP32 Pos Satpam COM6; otomatis cek wlan1)
:if ([:len [/interface find name="wlan1"]] > 0) do={
    /interface wireless security-profiles add name=sec-satpam mode=dynamic-keys authentication-types=wpa2-psk unicast-ciphers=aes-ccm group-ciphers=aes-ccm wpa2-pre-shared-key="PasswordAPB123"
    /interface wireless set [ find default-name=wlan1 ] ssid="WIFI_POS_SATPAM" mode=ap-bridge band=2ghz-b/g/n channel-width=20mhz frequency=auto security-profile=sec-satpam disabled=no
    /interface bridge port add bridge=bridge-satpam interface=wlan1 comment="WiFi Pos Satpam (VLAN 20 - 172.16.20.x)"
}

# 5. DHCP Client di bridge-satpam (agar MikroTik 2 mendapat IP 172.16.20.x)
/ip dhcp-client add interface=bridge-satpam disabled=no comment="IP Manajemen MikroTik Satpam"

/log info message="=== MIKROTIK 2 (POS SATPAM - VLAN 20 / 172.16.20.x) SELESAI ==="
