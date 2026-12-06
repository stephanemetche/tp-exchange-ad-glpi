#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - Serveur EXCHANGE - Etape 3 : installation d'Exchange Server SE (role Mailbox).
.DESCRIPTION
    Lance : Setup.exe /Mode:Install /Roles:Mailbox /InstallWindowsComponents
            /IAcceptExchangeServerLicenseTerms_DiagnosticDataON
    Duree : 30 a 60 minutes. Ne pas fermer la fenetre.
.PARAMETER SetupPath
    Lecteur de l'ISO Exchange montee (ex : E:\ ou D:\)
.EXAMPLE
    .\03-EXCH-Install.ps1 -SetupPath E:\
.NOTES
    Auteur : Stephane Metche
    Compte : AISSTEPHANE\steph (Admins du domaine + schema + entreprise)
#>
param(
    [string]$SetupPath = 'E:\'
)

$ErrorActionPreference = 'Stop'
$License = '/IAcceptExchangeServerLicenseTerms_DiagnosticDataON'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }

# ---------- Verifications ----------
$setup = Join-Path $SetupPath 'Setup.exe'
if (-not (Test-Path $setup)) { throw "Setup.exe introuvable dans $SetupPath. Montez l'ISO Exchange (double-clic) et indiquez la bonne lettre." }
Ok "Setup.exe trouve : $setup"

if ($env:USERDOMAIN -eq $env:COMPUTERNAME) { throw "Vous etes connecte avec un compte LOCAL. Connectez-vous avec AISSTEPHANE\steph." }
Ok "Compte du domaine : $env:USERDOMAIN\$env:USERNAME"

$sids = [Security.Principal.WindowsIdentity]::GetCurrent().Groups | ForEach-Object { $_.Value }
if (-not ($sids -match '-512$')) { throw "Le compte n'est pas Admin du domaine (deconnectez-vous/reconnectez-vous si vous venez d'etre ajoute)." }
Ok "Droits Admins du domaine"

$free = [math]::Round((Get-PSDrive C).Free / 1GB)
if ($free -lt 30) { throw "Seulement $free Go libres sur C:. Il en faut au moins 30." }
Ok "Espace disque libre sur C: : $free Go"

$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
Info "Memoire de la VM : $ram Go"

Write-Host "`nAvez-vous pris le SNAPSHOT 'Exchange avant install' ?" -ForegroundColor Red
$answer = Read-Host "(oui/non)"
if ($answer -ne 'oui') { Write-Host "Arret. Prenez le snapshot puis relancez." -ForegroundColor Yellow; exit 1 }

# ---------- Installation ----------
Info "Installation d'Exchange (30 a 60 minutes)..."
& $setup /Mode:Install /Roles:Mailbox /InstallWindowsComponents $License
if ($LASTEXITCODE -ne 0) { throw "Installation en echec (code $LASTEXITCODE). Journal : C:\ExchangeSetupLogs\ExchangeSetup.log" }

Ok "Exchange installe."
Write-Host "`nRedemarrez le serveur (Restart-Computer), puis testez :" -ForegroundColor Yellow
Write-Host "  https://exchange.aisstephane.lan/ecp  (administration)" -ForegroundColor Yellow
Write-Host "  https://exchange.aisstephane.lan/owa  (messagerie web)" -ForegroundColor Yellow
