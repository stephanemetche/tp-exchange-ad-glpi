#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - DC - Etape 4 : preparation de l'AD pour Exchange Server SE.
.DESCRIPTION
    Lance dans l'ordre :
      Setup.exe /PrepareSchema
      Setup.exe /PrepareAD /OrganizationName:<Org>
      Setup.exe /PrepareAllDomains
    ATTENTION : /PrepareSchema modifie le schema AD de facon IRREVERSIBLE.
    Faire un SNAPSHOT du DC avant.
.PARAMETER SetupPath
    Dossier contenant Setup.exe (lecteur de l'ISO Exchange montee, ex : E:\)
.PARAMETER OrgName
    Nom de l'organisation Exchange
.EXAMPLE
    .\04-DC-PrepareExchange.ps1 -SetupPath E:\
.NOTES
    Auteur : Stephane Metche
    Prerequis : vcredist_x64 installe, ISO Exchange SE montee
#>
param(
    [string]$SetupPath = 'E:\',
    [string]$OrgName   = 'AISMetche'
)

$ErrorActionPreference = 'Stop'
$License = '/IAcceptExchangeServerLicenseTerms_DiagnosticDataON'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }

# ---------- Verifications ----------
$setup = Join-Path $SetupPath 'Setup.exe'
if (-not (Test-Path $setup)) { throw "Setup.exe introuvable dans $SetupPath. Montez l'ISO Exchange et indiquez la bonne lettre (-SetupPath E:\)." }
Ok "Setup.exe trouve : $setup"

# Groupes requis : Admins du schema (-518) et Admins de l'entreprise (-519)
$sids = [Security.Principal.WindowsIdentity]::GetCurrent().Groups | ForEach-Object { $_.Value }
if (-not ($sids -match '-518$')) { throw "Le compte n'est pas membre des Administrateurs du schema." }
if (-not ($sids -match '-519$')) { throw "Le compte n'est pas membre des Administrateurs de l'entreprise." }
Ok "Droits Admins du schema + Admins de l'entreprise"

# Visual C++ redistributable
$vc = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                       'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
      Where-Object { $_.DisplayName -match 'Visual C\+\+.*x64' }
if ($vc) { Ok "Visual C++ x64 present : $(($vc.DisplayName | Select-Object -First 1))" }
else     { Warn "Aucun Visual C++ x64 detecte : installez vcredist_x64 avant de continuer." }

if (-not (Get-WindowsFeature RSAT-ADDS).Installed) {
    Install-WindowsFeature RSAT-ADDS | Out-Null
    Ok "RSAT-ADDS installe"
}

Write-Host "`n/PrepareSchema modifie le schema AD de facon IRREVERSIBLE." -ForegroundColor Red
$answer = Read-Host "Avez-vous pris un SNAPSHOT du DC ? (oui/non)"
if ($answer -ne 'oui') { Warn "Arret. Prenez le snapshot puis relancez."; exit 1 }

# ---------- Preparation ----------
$steps = @(
    @{ Name = 'PrepareSchema';     Args = @('/PrepareSchema', $License) },
    @{ Name = 'PrepareAD';         Args = @('/PrepareAD', "/OrganizationName:$OrgName", $License) },
    @{ Name = 'PrepareAllDomains'; Args = @('/PrepareAllDomains', $License) }
)

foreach ($s in $steps) {
    Info "Lancement de /$($s.Name) (plusieurs minutes)..."
    & $setup @($s.Args)
    if ($LASTEXITCODE -ne 0) { throw "/$($s.Name) a echoue (code $LASTEXITCODE). Journal : C:\ExchangeSetupLogs\ExchangeSetup.log" }
    Ok "/$($s.Name) termine"
}

Write-Host "`nAD pret pour Exchange (organisation : $OrgName)." -ForegroundColor Green
Write-Host "Prenez un SNAPSHOT 'AD pret Exchange', puis passez au serveur Exchange." -ForegroundColor Yellow
