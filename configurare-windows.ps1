#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Sala de informatică, Windows 10/11: pentru utilizatorul curent, Desktopul se resetează
  la fiecare pornire / autentificare, iar fundalul e blocat (politica „Desktop Wallpaper").

.DESCRIPTION
  Nu creează niciun cont: lucrează pentru utilizatorul care rulează scriptul
  (sau pentru cel dat cu -Utilizator, de ex. DOMENIU\nume).

  Ce face:
   1. creează șablonul Desktopului în C:\Sala\Sablon\Desktop. Dacă nu există încă, îl
      umple cu ce se află ACUM pe Desktopul utilizatorului (deci aranjează Desktopul
      așa cum vrei să rămână ÎNAINTE de a rula scriptul);
      Tot atunci păstrează și pozițiile iconițelor, din registrul utilizatorului
      (C:\Sala\Sablon\pozitii-desktop.xml). Windows le scrie în registru abia la
      deconectare, deci: aranjează iconițele, deconectează-te, autentifică-te din nou,
      apoi rulează scriptul. Ca să le schimbi mai târziu: -SalveazaPozitii;
   2. copiază imaginea de fundal în C:\Sala\fundal.jpg;
   3. creează sarcina programată „Sala - resetare Desktop" (rulează ca SYSTEM la pornirea
      calculatorului și la autentificarea utilizatorului). Ea:
        - refă Desktopul din șablon (robocopy /MIR: ce s-a adăugat dispare, ce s-a șters revine);
        - pune înapoi pozițiile iconițelor din șablon (sigur la pornirea calculatorului;
          la o reautentificare fără repornire, Windows le poate citi înainte de resetare);
        - rescrie în registrul utilizatorului politicile „Desktop Wallpaper" (Wallpaper,
          WallpaperStyle) și „Prevent changing desktop background" (NoChangingWallPaper);
   4. rulează o dată resetarea.

  ATENȚIE: pe contul pe care îl configurezi, tot ce e pe Desktop și nu e în șablon se
  șterge la fiecare pornire. Nu rula scriptul pe contul tău personal de administrator.
  Cel mai bine: autentifică-te cu contul comun al sălii, deschide PowerShell ca
  Administrator (UAC cu parola administratorului) și rulează scriptul de acolo.

  Rulare, cu scriptul și img\fundal.jpg pe stick:
     powershell -ExecutionPolicy Bypass -File .\configurare-windows.ps1
  Alt fundal:   ... -Fundal D:\poze\fundal.jpg
  Noile poziții ale iconițelor (după aranjare, deconectare și reautentificare):
                ... -SalveazaPozitii
  Altă țintă:   ... -Utilizator SALA\elev
  Anulare (păstrează C:\Sala și Desktopul):   ... -Dezinstaleaza

  Merge și pe Windows Home (politicile se scriu direct în registru, nu cer gpedit.msc).
  Limită: dacă Desktopul e redirecționat în OneDrive (cont Microsoft), nu se resetează.
#>
param(
    [string]$Utilizator = [Security.Principal.WindowsIdentity]::GetCurrent().Name,
    [string]$Fundal = (Join-Path $PSScriptRoot 'img\fundal.jpg'),
    [switch]$SalveazaPozitii,
    [switch]$Dezinstaleaza
)

$ErrorActionPreference = 'Stop'

$Radacina    = 'C:\Sala'
$Sablon      = "$Radacina\Sablon\Desktop"
$Pozitii     = "$Radacina\Sablon\pozitii-desktop.xml"
$CheiePoz    = 'Software\Microsoft\Windows\Shell\Bags\1\Desktop'   # pozițiile iconițelor
$FundalTinta = "$Radacina\fundal.jpg"
$ScriptRun   = "$Radacina\reseteaza-desktop.ps1"
$NumeSarcina = 'Sala - resetare Desktop'

function Scrie($text) { Write-Host "==> $text" }

# SID și profil ale utilizatorului țintă (merge și cu cont Microsoft / de domeniu)
try {
    $sid = ([Security.Principal.NTAccount]$Utilizator).Translate([Security.Principal.SecurityIdentifier]).Value
} catch {
    throw "Nu găsesc utilizatorul '$Utilizator'."
}
$prof = Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid }
if (-not $prof) {
    throw "Utilizatorul '$Utilizator' nu are încă profil: autentifică-te o dată cu el și rulează din nou."
}
$DesktopElev = Join-Path $prof.LocalPath 'Desktop'

# --- Anulare ---------------------------------------------------------------
if ($Dezinstaleaza) {
    Scrie "Șterg sarcina programată"
    Unregister-ScheduledTask -TaskName $NumeSarcina -Confirm:$false -ErrorAction SilentlyContinue

    $hiv = "Registry::HKEY_USERS\$sid"
    $incarcat = Test-Path $hiv
    if (-not $incarcat) {
        reg load 'HKU\SalaElev' "$($prof.LocalPath)\NTUSER.DAT" | Out-Null
        $hiv = 'Registry::HKEY_USERS\SalaElev'
    }
    try {
        $pol = "$hiv\Software\Microsoft\Windows\CurrentVersion\Policies"
        Remove-ItemProperty "$pol\System" -Name Wallpaper, WallpaperStyle -ErrorAction SilentlyContinue
        Remove-ItemProperty "$pol\ActiveDesktop" -Name NoChangingWallPaper -ErrorAction SilentlyContinue
    } finally {
        if (-not $incarcat) {
            [gc]::Collect(); [gc]::WaitForPendingFinalizers()
            reg unload 'HKU\SalaElev' | Out-Null
        }
    }
    Scrie "Gata. Folderul $Radacina a rămas; șterge-l manual dacă nu mai trebuie."
    return
}

# --- 1. Șablonul Desktopului (C:\Sala: doar Administratorii scriu, fiindcă rulează ca SYSTEM) ---
$sablonNou = -not (Test-Path $Sablon)
New-Item -ItemType Directory -Force -Path $Sablon | Out-Null
icacls $Radacina /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
if ($sablonNou -and (Test-Path $DesktopElev)) {
    Scrie "Șablon nou: copiez Desktopul curent ($DesktopElev)"
    robocopy $DesktopElev $Sablon /E /XJ /XF desktop.ini /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
}

# Pozițiile iconițelor: valorile cheii Bags\1\Desktop (IconLayouts, FFlags...) din registrul
# utilizatorului, așa cum le-a scris Explorer la ultima deconectare.
if ($sablonNou -or $SalveazaPozitii) {
    $hiv = "Registry::HKEY_USERS\$sid"
    $incarcat = Test-Path $hiv
    if (-not $incarcat) {
        reg load 'HKU\SalaElev' "$($prof.LocalPath)\NTUSER.DAT" | Out-Null
        $hiv = 'Registry::HKEY_USERS\SalaElev'
    }
    try {
        $cheie = Get-Item "$hiv\$CheiePoz" -ErrorAction SilentlyContinue
        if ($cheie -and ($cheie.GetValueNames() -contains 'IconLayouts')) {
            $cheie.GetValueNames() | ForEach-Object {
                [pscustomobject]@{
                    Nume    = $_
                    Tip     = $cheie.GetValueKind($_).ToString()
                    Valoare = $cheie.GetValue($_, $null, 'DoNotExpandEnvironmentNames')
                }
            } | Export-Clixml -Path $Pozitii
            $cheie.Close()
            Scrie "Pozițiile iconițelor salvate în $Pozitii"
        } else {
            Write-Warning "Windows nu a salvat încă pozițiile iconițelor. Deconectează-te, autentifică-te din nou și rulează scriptul cu -SalveazaPozitii."
        }
    } finally {
        if (-not $incarcat) {
            [gc]::Collect(); [gc]::WaitForPendingFinalizers()
            reg unload 'HKU\SalaElev' | Out-Null
        }
    }
}

# --- 2. Fundalul -------------------------------------------------------------------
if (Test-Path $Fundal) {
    Copy-Item $Fundal $FundalTinta -Force
    Scrie "Fundal: $Fundal -> $FundalTinta"
} else {
    Write-Warning "Nu găsesc imaginea de fundal ($Fundal); fundalul nu va fi blocat. Dă -Fundal <cale>."
}

# --- 3. Scriptul de resetare (rulează la fiecare pornire / logare) ---------------------
$continut = @'
# Generat de configurare-windows.ps1 — nu edita; rulează ca SYSTEM.
$Sid         = '__SID__'
$Sablon      = '__SABLON__'
$FundalTinta = '__FUNDAL__'
$Pozitii     = '__POZITII__'
$CheiePoz    = '__CHEIEPOZ__'

$prof = Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $Sid }
if (-not $prof) { exit 0 }

# 1) Desktopul din șablon (ce a adăugat elevul dispare, ce a șters revine)
robocopy $Sablon (Join-Path $prof.LocalPath 'Desktop') /MIR /XJ /XF desktop.ini /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null

# 2) Politicile pentru fundal, în registrul utilizatorului
function Scrie-Politici($hiv) {
    $sys = "$hiv\Software\Microsoft\Windows\CurrentVersion\Policies\System"
    $ad  = "$hiv\Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop"
    New-Item -Path $sys -Force | Out-Null
    New-Item -Path $ad  -Force | Out-Null
    New-ItemProperty -Path $sys -Name Wallpaper      -Value $FundalTinta -PropertyType String -Force | Out-Null
    New-ItemProperty -Path $sys -Name WallpaperStyle -Value '10'         -PropertyType String -Force | Out-Null  # 10 = Fill
    New-ItemProperty -Path $ad  -Name NoChangingWallPaper -Value 1       -PropertyType DWord  -Force | Out-Null
}

# 3) Pozițiile iconițelor din șablon (cheia Bags\1\Desktop, rescrisă de la zero)
function Scrie-Pozitii($hiv) {
    $cheie = "$hiv\$CheiePoz"
    if (Test-Path $cheie) { Remove-Item $cheie -Recurse -Force }
    New-Item -Path $cheie -Force | Out-Null
    foreach ($v in (Import-Clixml -Path $Pozitii)) {
        New-ItemProperty -Path $cheie -Name $v.Nume -Value $v.Valoare -PropertyType $v.Tip -Force | Out-Null
    }
}

function Scrie-Registru($hiv) {
    if (Test-Path $FundalTinta) { Scrie-Politici $hiv }
    if (Test-Path $Pozitii)     { Scrie-Pozitii  $hiv }
}

if ((Test-Path $FundalTinta) -or (Test-Path $Pozitii)) {
    $hiv = "Registry::HKEY_USERS\$Sid"
    if (Test-Path $hiv) {                       # utilizatorul e autentificat
        Scrie-Registru $hiv
    } else {                                    # încărcăm NTUSER.DAT
        reg load 'HKU\SalaElev' (Join-Path $prof.LocalPath 'NTUSER.DAT') | Out-Null
        if ($LASTEXITCODE -eq 0) {
            try { Scrie-Registru 'Registry::HKEY_USERS\SalaElev' }
            finally {
                [gc]::Collect(); [gc]::WaitForPendingFinalizers()
                reg unload 'HKU\SalaElev' | Out-Null
            }
        }
    }
}
'@
$continut = $continut.Replace('__SID__', $sid).Replace('__SABLON__', $Sablon).Replace('__FUNDAL__', $FundalTinta).Replace('__POZITII__', $Pozitii).Replace('__CHEIEPOZ__', $CheiePoz)
Set-Content -Path $ScriptRun -Value $continut -Encoding UTF8

# --- 4. Sarcina programată ---------------------------------------------------------------
Scrie "Creez sarcina '$NumeSarcina'"
$actiune = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptRun`""
$declansatoare = @(
    (New-ScheduledTaskTrigger -AtStartup),
    (New-ScheduledTaskTrigger -AtLogOn -User $Utilizator)
)
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$setari = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
Register-ScheduledTask -TaskName $NumeSarcina -Action $actiune -Trigger $declansatoare `
    -Principal $principal -Settings $setari -Force | Out-Null

# --- 5. Prima rulare ---------------------------------------------------------------------------
Scrie "Rulez prima resetare"
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ScriptRun

Scrie "Gata."
Write-Host ""
Write-Host "  Utilizator: $Utilizator"
Write-Host "  Șablonul Desktopului: $Sablon  (pune aici ce trebuie să rămână pe Desktop)"
Write-Host "  Pozițiile iconițelor: $(if (Test-Path $Pozitii) { $Pozitii } else { 'nesalvate (vezi -SalveazaPozitii)' })"
Write-Host "  Resetarea se face la pornire și la autentificare."
Write-Host "  Fundalul e blocat prin politică; dacă schimbi imaginea, rulează din nou scriptul."
