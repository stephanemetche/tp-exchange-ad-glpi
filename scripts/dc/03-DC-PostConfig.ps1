#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - DC - Etape 3 : zone DNS inversee, redirecteur et tests.
.DESCRIPTION
    - Cree la zone inversee 60.168.192.in-addr.arpa
    - Ajoute l'enregistrement PTR du DC
    - Redirecteur DNS vers la passerelle NAT (acces Internet pour les telechargements)
    - Verifie le domaine et le DNS dans les deux sens
.NOTES
    Auteur : Stephane Metche
    A lancer apres le redemarrage, connecte en AISSTEPHANE\Administrateur
#>

$ErrorActionPreference = 'Stop'

# ---------- Parametres ----------
$DomainName  = 'aisstephane.lan'
$NetworkId   = '192.168.60.0/24'
$ReverseZone = '60.168.192.in-addr.arpa'
$DcIP        = '192.168.60.101'
$DcFqdn      = "dc01.$DomainName"
$Forwarder   = '192.168.60.2'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }
function Fail($m) { Write-Host "[KO]   $m" -ForegroundColor Red }

Import-Module ActiveDirectory, DnsServer

# ---------- 1. Zone inversee ----------
if (-not (Get-DnsServerZone -Name $ReverseZone -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -NetworkId $NetworkId -ReplicationScope Forest
    Ok "Zone inversee $ReverseZone creee"
} else { Info "Zone inversee deja presente" }

# ---------- 2. PTR du DC ----------
if (-not (Get-DnsServerResourceRecord -ZoneName $ReverseZone -Name '101' -RRType Ptr -ErrorAction SilentlyContinue)) {
    Add-DnsServerResourceRecordPtr -ZoneName $ReverseZone -Name '101' -PtrDomainName "$DcFqdn."
    Ok "PTR 101 -> $DcFqdn ajoute"
} else { Info "PTR du DC deja present" }

# ---------- 3. Redirecteur DNS ----------
Set-DnsServerForwarder -IPAddress $Forwarder
Ok "Redirecteur DNS : $Forwarder"

# ---------- 4. Tests ----------
Write-Host "`n===== TESTS =====" -ForegroundColor Yellow
try { $d = Get-ADDomain; Ok "Domaine AD : $($d.DNSRoot) (NetBIOS $($d.NetBIOSName))" } catch { Fail "Domaine AD introuvable" }
try { $r = Resolve-DnsName $DcFqdn -Type A -DnsOnly; Ok "Resolution directe : $DcFqdn -> $($r.IPAddress)" } catch { Fail "Resolution directe de $DcFqdn" }
try { $p = Resolve-DnsName $DcIP -Type PTR -DnsOnly; Ok "Resolution inverse : $DcIP -> $($p.NameHost)" } catch { Fail "Resolution inverse de $DcIP" }
try { $null = Resolve-DnsName 'www.microsoft.com' -DnsOnly; Ok "Resolution Internet OK" } catch { Fail "Pas de resolution Internet (redirecteur ?)" }
if (Get-WindowsFeature RSAT-ADDS | Where-Object Installed) { Ok "RSAT-ADDS installe" } else { Fail "RSAT-ADDS absent : Install-WindowsFeature RSAT-ADDS" }

Write-Host "`nSi tout est vert : prenez un SNAPSHOT 'DC OK' avant 04-DC-PrepareExchange.ps1" -ForegroundColor Yellow
