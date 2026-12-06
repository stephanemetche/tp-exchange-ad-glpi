#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - DC - Etape 2 : roles AD DS + DNS et promotion en controleur de domaine.
.DESCRIPTION
    - Installe AD DS + DNS (+ outils d'administration, dont RSAT-ADDS)
    - Cree la foret aisstephane.lan (NetBIOS AISSTEPHANE)
    - Niveau fonctionnel Windows Server 2016 (compatible Exchange)
    - Le serveur redemarre automatiquement a la fin
.NOTES
    Auteur : Stephane Metche
#>

$ErrorActionPreference = 'Stop'

# ---------- Parametres ----------
$DomainName = 'aisstephane.lan'
$NetBios    = 'AISSTEPHANE'
$ExpectedName = 'DC01'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }

# ---------- Verifications ----------
if ($env:COMPUTERNAME -ne $ExpectedName) { throw "Le serveur s'appelle $env:COMPUTERNAME au lieu de $ExpectedName. Lancez d'abord 01-DC-Config.ps1." }
if (-not (Get-NetIPAddress -IPAddress '192.168.60.101' -ErrorAction SilentlyContinue)) { throw "L'IP fixe 192.168.60.101 n'est pas configuree." }
Ok "Nom et IP verifies"

# ---------- 1. Installation des roles ----------
Info "Installation des roles AD DS et DNS (quelques minutes)..."
Install-WindowsFeature -Name AD-Domain-Services, DNS -IncludeManagementTools | Out-Null
Ok "Roles AD DS et DNS installes"

# ---------- 2. Promotion ----------
Write-Host "`nMot de passe DSRM (mode restauration des services d'annuaire)." -ForegroundColor Yellow
Write-Host "C'est un mot de passe de secours : NOTEZ-LE." -ForegroundColor Yellow
$dsrm = Read-Host -AsSecureString "Mot de passe DSRM"

Info "Promotion en controleur de domaine de $DomainName..."
Install-ADDSForest `
    -DomainName $DomainName `
    -DomainNetbiosName $NetBios `
    -ForestMode WinThreshold `
    -DomainMode WinThreshold `
    -InstallDns `
    -SafeModeAdministratorPassword $dsrm `
    -Force

# Le serveur redemarre tout seul.
# Reconnexion ensuite avec : AISSTEPHANE\Administrateur
# Puis lancer : 03-DC-PostConfig.ps1
