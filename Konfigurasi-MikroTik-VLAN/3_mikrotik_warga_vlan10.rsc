# =====================================================================
#  3. MIKROTIK WARGA (ROUTER 3 - ACCESS POINT / BRIDGE VLAN 10)
#  Koneksi : Switch Pasif Port 3 ---> ether1 (MikroTik Warga)
#  Wi-Fi   : SSID "WIFI_WARGA_APB" / Password "PasswordAPB123"
#  Subnet  : 10.10.10.0/24 (otomatis DHCP dari MikroTik 1 Kontroler)
#  Akses   : TIDAK BISA membuka Website Monitoring Admin/Satpam
#            (hanya kirim sinyal panik/sensor & internet)
# =====================================================================

/system identity set name="MikroTik-3-Warga"

# 1. Buat Bridge untuk jaringan Warga (VLAN 10 -> 10.10.10.0/24)
/interface bridge add name=bridge-warga comment="Bridge VLAN 10 Warga (10.10.10.0/24)"

# 2. PILIH MODE ETHER1 SESUAI JENIS SWITCH ANDA:
#    --- OPSI A (DEFAULT): Switch di tengah adalah SWITCH PASIF (UNMANAGED) ---
/interface vlan add name=vlan10-in vlan-id=10 interface=ether1 comment="Terima VLAN 10 dari Switch Pasif"
/interface bridge port add bridge=bridge-warga interface=vlan10-in comment="Uplink VLAN 10"

#    --- OPSI B: Jika Switch adalah MANAGED SWITCH (Port 3 sudah Untagged/Access VLAN 10) ---
#    Hapus 2 baris Opsi A di atas, lalu aktifkan baris ini:
#    /interface bridge port add bridge=bridge-warga interface=ether1 comment="Uplink Access VLAN 10"

# 3. Masukkan port LAN yang tersedia (ether2 s/d ether5) ke Bridge VLAN 10
:if ([:len [/interface find name="ether2"]] > 0) do={ /interface bridge port add bridge=bridge-warga interface=ether2 }
:if ([:len [/interface find name="ether3"]] > 0) do={ /interface bridge port add bridge=bridge-warga interface=ether3 }
:if ([:len [/interface find name="ether4"]] > 0) do={ /interface bridge port add bridge=bridge-warga interface=ether4 }
:if ([:len [/interface find name="ether5"]] > 0) do={ /interface bridge port add bridge=bridge-warga interface=ether5 }

# 4. Wi-Fi SSID Warga (sesuai daftar WiFi firmware ESP32 Warga COM5 & COM11; otomatis cek wlan1)
:if ([:len [/interface find name="wlan1"]] > 0) do={
    /interface wireless security-profiles add name=sec-warga mode=dynamic-keys authentication-types=wpa2-psk unicast-ciphers=aes-ccm group-ciphers=aes-ccm wpa2-pre-shared-key="PasswordAPB123"
    /interface wireless set [ find default-name=wlan1 ] ssid="WIFI_WARGA_APB" mode=ap-bridge band=2ghz-b/g/n channel-width=20mhz frequency=auto security-profile=sec-warga disabled=no
    /interface bridge port add bridge=bridge-warga interface=wlan1 comment="WiFi Warga (VLAN 10 - 10.10.10.x)"
}

# 5. DHCP Client di bridge-warga (agar MikroTik 3 mendapat IP 10.10.10.x)
/ip dhcp-client add interface=bridge-warga disabled=no comment="IP Manajemen MikroTik Warga"

/log info message="=== MIKROTIK 3 (WARGA - VLAN 10 / 10.10.10.x) SELESAI ==="
