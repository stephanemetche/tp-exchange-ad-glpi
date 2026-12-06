#Requires -RunAsAdministrator
<#
.SYNOPSIS
    TP Exchange - Serveur EXCHANGE - Etape 2 : prerequis d'Exchange Server SE.
.DESCRIPTION
    Dans l'ordre (l'ordre compte) :
      1. Fonctionnalites Windows : IIS (Web-Server) + Media Foundation + RSAT-ADDS
         -> IIS doit exister AVANT URL Rewrite ; Media Foundation AVANT UCMA
      2. Visual C++ (vcredist_x64)
      3. UCMA 4.0 (UcmaRuntimeSetup.exe)
      4. IIS URL Rewrite (rewrite_amd64*.msi)
    Les autres fonctionnalites Windows seront ajoutees par Setup.exe /InstallWindowsComponents.
.PARAMETER InstallPath
    Dossier contenant vcredist_x64.exe, UcmaRuntimeSetup.exe et rewrite_amd64*.msi
.NOTES
    Auteur : Stephane Metche
    Un redemarrage est demande a la fin.
#>
param(
    [string]$InstallPath = 'C:\Install'
)

$ErrorActionPreference = 'Stop'

function Ok($m)   { Write-Host "[OK]   $m" -ForegroundColor Green }
function Info($m) { Write-Host "[INFO] $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }

function Find-Installer($pattern) {
    $f = Get-ChildItem -Path $InstallPath -Filter $pattern -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $f) { throw "Fichier '$pattern' introuvable dans $InstallPath." }
    return $f.FullName
}

function Run-Installer($file, $arguments, $label) {
    Info "Installation de $label..."
    $p = Start-Process -FilePath $file -ArgumentList $arguments -Wait -PassThru
    # 0 = OK, 3010 = OK mais redemarrage requis, 1638 = deja installe
    if ($p.ExitCode -in 0, 3010, 1638) { Ok "$label installe (code $($p.ExitCode))" }
    else { throw "$label : echec (code $($p.ExitCode))" }
}

# ---------- 0. Verifications ----------
if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) { throw "Le serveur n'est pas dans le domaine. Lancez d'abord 01-EXCH-Config.ps1." }
Ok "Serveur membre du domaine $((Get-CimInstance Win32_ComputerSystem).Domain)"

$vcredist = Find-Installer 'vcredist*x64*.exe'
$ucma     = Find-Installer 'UcmaRuntimeSetup*.exe'
$rewrite  = Find-Installer 'rewrite_amd64*.msi'
Ok "Les 3 installateurs sont presents dans $InstallPath"

# ---------- 1. Fonctionnalites Windows ----------
Info "Installation de IIS, Media Foundation et RSAT-ADDS (quelques minutes)..."
$res = Install-WindowsFeature -Name Web-Server, Server-Media-Foundation, RSAT-ADDS -IncludeManagementTools
Ok "Fonctionnalites Windows installees"

# ---------- 2. Visual C++ ----------
Run-Installer $vcredist '/install /quiet /norestart' 'Visual C++ x64'

# ---------- 3. UCMA ----------
Run-Installer $ucma '/quiet /norestart' 'UCMA 4.0'

# ---------- 4. URL Rewrite ----------
Run-Installer 'msiexec.exe' "/i `"$rewrite`" /quiet /norestart" 'IIS URL Rewrite'

# ---------- Bilan ----------
$net = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Release
if ($net -ge 528040) { Ok ".NET Framework 4.8 ou plus present (release $net)" }
else { Warn ".NET Framework 4.8 absent (release $net) : a installer avant Exchange" }

Write-Host "`nPrerequis installes. Redemarrage dans 10 secondes..." -ForegroundColor Yellow
Write-Host "Ensuite : snapshot 'Exchange avant install' puis 03-EXCH-Install.ps1" -ForegroundColor Yellow
Start-Sleep -Seconds 10
Restart-Computer -Force
