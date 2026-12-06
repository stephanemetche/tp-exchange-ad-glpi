#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - DC - Etape 1 : configuration de base du serveur.
.DESCRIPTION
    - Fuseau horaire Paris
    - IP fixe 192.168.60.101/24, passerelle 192.168.60.2, DNS = lui-meme
    - Blocage des mises a jour automatiques (equivalent SConfig option 5 : Manuel)
    - Renommage en DC01 puis redemarrage
.NOTES
    Auteur : Stephane Metche
    Lancer : PowerShell en administrateur
             Set-ExecutionPolicy -Scope Process Bypass -Force
             .\01-DC-Config.ps1
#>

$ErrorActionPreference = 'Stop'

# ---------- Parametres ----------
$NewName = 'DC01'
$IP      = '192.168.60.101'
$Prefix  = 24
$Gateway = '192.168.60.2'
$DNS     = '192.168.60.101'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }

# ---------- 1. Fuseau horaire ----------
Set-TimeZone -Id 'Romance Standard Time'
Ok "Fuseau horaire : Paris"

# ---------- 2. IP fixe ----------
$adapter = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $adapter) { throw "Aucune carte reseau active trouvee." }
Info "Carte reseau utilisee : $($adapter.Name)"

Set-NetIPInterface -InterfaceIndex $adapter.ifIndex -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Remove-NetIPAddress -Confirm:$false
Get-NetRoute -InterfaceIndex $adapter.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Remove-NetRoute -Confirm:$false

New-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $IP -PrefixLength $Prefix -DefaultGateway $Gateway | Out-Null
Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $DNS
Ok "IP $IP/$Prefix, passerelle $Gateway, DNS $DNS"

# ---------- 3. Bloquer les mises a jour automatiques ----------
$au = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
New-Item -Path $au -Force | Out-Null
Set-ItemProperty -Path $au -Name NoAutoUpdate -Value 1 -Type DWord
Ok "Mises a jour automatiques bloquees (a verifier dans SConfig, option 5)"

# ---------- 4. Renommage + redemarrage ----------
if ($env:COMPUTERNAME -ne $NewName) {
    Rename-Computer -NewName $NewName -Force
    Ok "Serveur renomme en $NewName"
    Write-Host "`nRedemarrage dans 10 secondes... Ensuite : 02-DC-Promote.ps1" -ForegroundColor Yellow
    Start-Sleep -Seconds 10
    Restart-Computer -Force
} else {
    Ok "Le serveur s'appelle deja $NewName"
}
