#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - Serveur EXCHANGE - Etape 1 : IP fixe, DNS, MAJ, renommage + jonction au domaine.
.DESCRIPTION
    - Fuseau horaire Paris
    - IP fixe 192.168.60.102/24, passerelle 192.168.60.2, DNS = DC (192.168.60.101)
    - Blocage des mises a jour automatiques (equivalent SConfig option 5 : Manuel)
    - Renommage en EXCHANGE + jonction au domaine aisstephane.lan, puis redemarrage
.NOTES
    Auteur : Stephane Metche
    Prerequis : DC01 allume.
    Lancer : Set-ExecutionPolicy -Scope Process Bypass -Force ; .\01-EXCH-Config.ps1
#>

$ErrorActionPreference = 'Stop'

# ---------- Parametres ----------
$NewName    = 'EXCHANGE'
$IP         = '192.168.60.102'
$Prefix     = 24
$Gateway    = '192.168.60.2'
$DNS        = '192.168.60.101'
$DomainName = 'aisstephane.lan'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }

# ---------- 1. Fuseau horaire ----------
Set-TimeZone -Id 'Romance Standard Time'
Ok "Fuseau horaire : Paris"

# ---------- 2. IP fixe ----------
$adapter = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $adapter) { throw "Aucune carte reseau active trouvee." }
Info "Carte reseau utilisee : $($adapter.Name)"

$current = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
if ($current.IPAddress -contains $IP) {
    Info "IP $IP deja configuree, on n'y touche pas"
} else {
    Set-NetIPInterface -InterfaceIndex $adapter.ifIndex -Dhcp Disabled
    $current | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    Get-NetRoute -InterfaceIndex $adapter.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false
    New-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $IP -PrefixLength $Prefix -DefaultGateway $Gateway | Out-Null
}
Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $DNS
Ok "IP $IP/$Prefix, passerelle $Gateway, DNS $DNS (le DC)"

# ---------- 3. Bloquer les mises a jour automatiques ----------
$au = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
New-Item -Path $au -Force | Out-Null
Set-ItemProperty -Path $au -Name NoAutoUpdate -Value 1 -Type DWord
Ok "Mises a jour automatiques bloquees (a verifier dans SConfig, option 5)"

# ---------- 4. Verifier que le DC repond ----------
# Une adresse IP fraichement posee reste quelques secondes "en cours de validation" :
# on attend qu'elle soit prete, puis on retente la resolution DNS plusieurs fois.
Info "Attente de la disponibilite de la carte reseau..."
for ($i = 0; $i -lt 20; $i++) {
    $state = (Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $IP -ErrorAction SilentlyContinue).AddressState
    if ($state -eq 'Preferred') { break }
    Start-Sleep -Seconds 2
}
Clear-DnsClientCache

$found = $false
for ($i = 1; $i -le 10; $i++) {
    try {
        $null = Resolve-DnsName $DomainName -Server $DNS -DnsOnly -ErrorAction Stop
        $found = $true; break
    } catch {
        Info "Tentative $i/10 : le DC ne repond pas encore, nouvel essai dans 3 s..."
        Start-Sleep -Seconds 3
    }
}
if (-not $found) { throw "Impossible de trouver $DomainName. Le DC01 est-il allume ? (ping 192.168.60.101)" }
Ok "Le domaine $DomainName est trouve via le DNS du DC"

# ---------- 5. Renommage + jonction au domaine ----------
Write-Host "`nCompte autorise a joindre le domaine (ex : AISSTEPHANE\steph)" -ForegroundColor Yellow
$cred = Get-Credential -Message "Compte administrateur du domaine $DomainName"

if ($env:COMPUTERNAME -ne $NewName) {
    Add-Computer -DomainName $DomainName -NewName $NewName -Credential $cred -Force
} else {
    Add-Computer -DomainName $DomainName -Credential $cred -Force
}
Ok "Serveur renomme en $NewName et joint au domaine $DomainName"

Write-Host "`nRedemarrage dans 10 secondes..." -ForegroundColor Yellow
Write-Host "Ensuite, connectez-vous avec AISSTEPHANE\steph puis lancez 02-EXCH-Prereqs.ps1" -ForegroundColor Yellow
Start-Sleep -Seconds 10
Restart-Computer -Force
