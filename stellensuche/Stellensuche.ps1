# ============================================================================
#  Stellensuche - holt aktuelle Stellen aus der Jobbörse der Bundesagentur
#  für Arbeit und erstellt daraus die Seite Stellenliste.html.
#
#  Start: Doppelklick auf "Stellen_suchen.bat".
#
#  Status und Notizen trägst du direkt auf der Seite ein. Der Browser
#  speichert sie und sie bleiben bei jedem neuen Lauf erhalten.
# ============================================================================

# ---------------------------- EINSTELLUNGEN ---------------------------------
# Suchbegriffe, Ort, Umkreis und Zeitraum stehen in "Suchbegriffe.txt".
# Die Werte hier gelten nur, wenn dort nichts steht.

$Ort       = 'Hannover'
$UmkreisKm = 50
$VeroeffentlichtSeitTagen = 30

# Stellen mit Homeoffice werden zusätzlich in ganz Deutschland gesucht
$HomeofficeBundesweit = $true

# Stellen von Zeitarbeitsfirmen / Personaldienstleistern einschließen?
$MitZeitarbeit = $true

# Höchstens so viele Seiten (je 100 Treffer) pro Suchbegriff abfragen
$MaxSeiten = 3

# Stellen entfernen, die so viele Tage nicht mehr gefunden wurden
$EntfernenNachTagen = 30

# Wörter im Stellentitel, die auf eine gute Passung hinweisen
$WoerterHoch = @('delphi', 'pascal', 'embarcadero', 'rad studio', 'testautomat', 'playwright', 'ranorex',
                 'dynamics', 'x++', 'd365', 'erp', 'qualitätssicher', 'quality', 'qa ', 'qa-', 'tester',
                 'test engineer', 'test automation', 'c#', '.net', 'sql')
# Wörter im Stellentitel, die zumindest grundsätzlich passen
$WoerterMittel = @('software', 'entwickler', 'developer', 'engineer', 'programmier', 'anwendungsentwick', 'informatiker')
# Stellen mit diesen Wörtern im Titel werden aussortiert
$WoerterAusschluss = @('werkstudent', 'praktikum', 'praktikant', 'ausbildung', 'azubi', 'duales studium',
                       'systemintegration', 'abschlussarbeit', 'bachelorarbeit', 'masterarbeit',
                       'sales', 'vertrieb', 'account manager')

# ----------------------------------------------------------------------------

$ErrorActionPreference = 'Stop'
$Basis     = Split-Path -Parent $PSScriptRoot
$Ausgabe   = Join-Path $Basis 'Stellenliste.html'
$Datenbank = Join-Path $PSScriptRoot 'stellen_daten.json'
$Vorlage   = Join-Path $PSScriptRoot 'vorlage.html'
$Heute     = (Get-Date).ToString('yyyy-MM-dd')
$ApiUrl    = 'https://rest.arbeitsagentur.de/jobboerse/jobsuche-service/pc/v6/jobs'
$Kopf      = @{ 'X-API-Key' = 'jobboerse-jobsuche' }
$LinkBasis = 'https://www.arbeitsagentur.de/jobsuche/jobdetail/'

Add-Type -AssemblyName System.Web.Extensions
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$Json.MaxJsonLength = 100MB
$Utf8 = New-Object Text.UTF8Encoding($false)

# ---------------------------- Hilfsfunktionen -------------------------------

function Get-Wert($obj, [string[]]$pfad) {
    $x = $obj
    foreach ($p in $pfad) {
        if ($null -eq $x) { return $null }
        if ($p -match '^\d+$') { if ($x.Count -gt [int]$p) { $x = $x[[int]$p] } else { return $null } }
        elseif ($x.ContainsKey($p)) { $x = $x[$p] } else { return $null }
    }
    return $x
}

function Invoke-Jobsuche([hashtable]$parameter) {
    $qs = ($parameter.GetEnumerator() | ForEach-Object { "$($_.Key)=$([Uri]::EscapeDataString([string]$_.Value))" }) -join '&'
    for ($versuch = 1; $versuch -le 3; $versuch++) {
        try {
            $antwort = Invoke-WebRequest -Uri "$ApiUrl`?$qs" -Headers $Kopf -UseBasicParsing -TimeoutSec 60
            $text = [Text.Encoding]::UTF8.GetString($antwort.RawContentStream.ToArray())
            return $Json.DeserializeObject($text)
        } catch {
            if ($versuch -eq 3) { Write-Host "   Abfrage fehlgeschlagen: $($_.Exception.Message)" -ForegroundColor Yellow; return $null }
            Start-Sleep -Seconds (2 * $versuch)
        }
    }
}

# Kurze Wörter müssen alleine stehen (z. B. "Delphi", aber nicht "Hotel Delphin")
$GanzeWoerter = @('delphi', 'pascal', 'erp', 'qa', 'd365')
function Test-Wort([string]$text, [string]$wort) {
    $w = $wort.Trim()
    if ($GanzeWoerter -contains $w) {
        return $text -match ('(?<![a-zäöüß0-9])' + [regex]::Escape($w) + '(?![a-zäöüß0-9])')
    }
    return $text.Contains($wort)
}

function Get-Passung([string]$titel) {
    $t = ' ' + $titel.ToLower() + ' '
    foreach ($w in $WoerterAusschluss) { if (Test-Wort $t $w) { return $null } }
    foreach ($w in $WoerterHoch)       { if (Test-Wort $t $w) { return 'hoch' } }
    foreach ($w in $WoerterMittel)     { if (Test-Wort $t $w) { return 'mittel' } }
    return $null
}

function Get-HomeofficeText($s) {
    if (-not (Get-Wert $s @('homeofficemoeglich'))) { return 'nein' }
    switch (Get-Wert $s @('homeofficetyp')) {
        'NACH_VEREINBARUNG' { 'nach Vereinbarung' }
        'ANGABE_IN_PROZENT' { 'teilweise' }
        'AUSSCHLIESSLICH'   { 'komplett' }
        default             { 'ja' }
    }
}

function Read-Suchbegriffe([string]$pfad) {
    $bytes = [IO.File]::ReadAllBytes($pfad)
    $text = [Text.Encoding]::UTF8.GetString($bytes)
    if ($text.Contains([char]0xFFFD)) { $text = [Text.Encoding]::Default.GetString($bytes) }   # alte Windows-Kodierung
    $text = $text.TrimStart([char]0xFEFF)
    $profile = [ordered]@{}
    $gruppe = 'Allgemein'
    $nr = 0
    foreach ($zeile in ($text -split "`r?`n")) {
        $nr++
        $z = $zeile.Trim()
        if ($z -eq '' -or $z.StartsWith('#')) { continue }
        if ($z -match '^\[(.+)\]$') { $gruppe = $Matches[1].Trim(); continue }
        if ($z -match '^(ort|umkreis[^=]*|tage[^=]*)\s*=\s*(.*)$') {
            $name = $Matches[1].ToLower(); $wert = $Matches[2].Trim()
            if ($name -eq 'ort') { if ($wert) { $script:Ort = $wert } }
            elseif ($name.StartsWith('umkreis')) {
                if ($wert -match '^\d+$') { $script:UmkreisKm = [int]$wert }
                else { Write-Host "  Hinweis: Zeile $nr - Umkreis muss eine Zahl sein, verwende $script:UmkreisKm km." -ForegroundColor Yellow }
            } else {
                if ($wert -match '^\d+$') { $script:VeroeffentlichtSeitTagen = [Math]::Min(100, [Math]::Max(1, [int]$wert)) }
                else { Write-Host "  Hinweis: Zeile $nr - Tage müssen eine Zahl sein, verwende $script:VeroeffentlichtSeitTagen." -ForegroundColor Yellow }
            }
            continue
        }
        if (-not $profile.Contains($gruppe)) { $profile[$gruppe] = New-Object System.Collections.ArrayList }
        if ($profile[$gruppe] -notcontains $z) { [void]$profile[$gruppe].Add($z) }
    }
    return $profile
}

# ------------------------------- Ablauf -------------------------------------

Write-Host ''
Write-Host '  Stellensuche - Jobbörse der Bundesagentur für Arbeit' -ForegroundColor Cyan
Write-Host '  ----------------------------------------------------'

$BegriffeDatei = Join-Path $Basis 'Suchbegriffe.txt'
if (-not (Test-Path $BegriffeDatei)) {
    Write-Host "`n  Die Datei Suchbegriffe.txt fehlt im Ordner $Basis." -ForegroundColor Red
    exit 1
}
$Suchprofile = Read-Suchbegriffe $BegriffeDatei
$alleBegriffe = @($Suchprofile.Values | ForEach-Object { $_ })
if ($alleBegriffe.Count -eq 0) {
    Write-Host "`n  In Suchbegriffe.txt steht kein Suchbegriff. Bitte mindestens einen eintragen." -ForegroundColor Red
    exit 1
}
# Eigene Suchbegriffe im Stellentitel zählen als gute Passung
foreach ($b in $alleBegriffe) { $WoerterHoch += $b.ToLower() }
Write-Host "  Suche: $($alleBegriffe.Count) Begriffe · $Ort + $UmkreisKm km und Homeoffice bundesweit · letzte $VeroeffentlichtSeitTagen Tage"

# Bisherige Daten laden
$alt = @{}
if (Test-Path $Datenbank) {
    try { foreach ($z in @($Json.DeserializeObject([IO.File]::ReadAllText($Datenbank, $Utf8)))) { if ($z) { $alt[$z['ref']] = $z } } }
    catch { Write-Host "  Hinweis: Die bisherigen Daten konnten nicht gelesen werden ($($_.Exception.Message))." -ForegroundColor Yellow }
}
Write-Host "  Bisher bekannt: $($alt.Count) Stellen"

$gefunden = @{}
foreach ($profil in $Suchprofile.Keys) {
    foreach ($begriff in $Suchprofile[$profil]) {
        $laeufe = @(@{ Art = 'Region'; Param = @{ wo = $Ort; umkreis = $UmkreisKm } })
        if ($HomeofficeBundesweit) { $laeufe += @{ Art = 'Bundesweit'; Param = @{} } }
        foreach ($lauf in $laeufe) {
            $anzahl = 0
            for ($seite = 1; $seite -le $MaxSeiten; $seite++) {
                $p = @{ was = $begriff; angebotsart = 1; veroeffentlichtseit = $VeroeffentlichtSeitTagen; size = 100; page = $seite }
                if (-not $MitZeitarbeit) { $p['zeitarbeit'] = 'false' }
                foreach ($k in $lauf.Param.Keys) { $p[$k] = $lauf.Param[$k] }
                $daten = Invoke-Jobsuche $p
                $liste = @(Get-Wert $daten @('ergebnisliste'))
                if ($null -eq $daten -or $liste.Count -eq 0 -or $null -eq $liste[0]) { break }
                foreach ($s in $liste) {
                    $ref = Get-Wert $s @('referenznummer'); if (-not $ref) { continue }
                    if ($lauf.Art -eq 'Bundesweit' -and -not (Get-Wert $s @('homeofficemoeglich'))) { continue }
                    $titel = [string](Get-Wert $s @('stellenangebotsTitel'))
                    $passung = Get-Passung $titel
                    if (-not $passung) { continue }
                    $entf = Get-Wert $s @('entfernung')
                    if ($gefunden.ContainsKey($ref)) {
                        $g = $gefunden[$ref]
                        if ($g['profil'] -notlike "*$profil*") { $g['profil'] = "$($g['profil']), $profil" }
                        if ($null -ne $entf -and $null -eq $g['km']) { $g['km'] = [int]$entf }
                        continue
                    }
                    $gefunden[$ref] = @{
                        'ref'            = $ref
                        'passung'        = $passung
                        'titel'          = $titel
                        'firma'          = [string](Get-Wert $s @('firma'))
                        'ort'            = [string](Get-Wert $s @('stellenlokationen', '0', 'adresse', 'ort'))
                        'km'             = if ($null -ne $entf) { [int]$entf } else { $null }
                        'homeoffice'     = Get-HomeofficeText $s
                        'profil'         = $profil
                        'veroeffentlicht'= [string](Get-Wert $s @('datumErsteVeroeffentlichung'))
                        'link'           = $LinkBasis + $ref
                    }
                    $anzahl++
                }
                if ($liste.Count -lt 100) { break }
                Start-Sleep -Milliseconds 300
            }
            Write-Host ("  {0,-27} {1,-11} {2,4} Treffer" -f $begriff, $lauf.Art, $anzahl)
            Start-Sleep -Milliseconds 300
        }
    }
}

# Mit den bisherigen Daten zusammenführen
$ergebnis = New-Object System.Collections.ArrayList; $neuZahl = 0
foreach ($ref in $gefunden.Keys) {
    $e = $gefunden[$ref]
    if ($alt.ContainsKey($ref) -and $alt[$ref]['gefunden']) { $e['gefunden'] = $alt[$ref]['gefunden'] }
    else { $e['gefunden'] = $Heute; $neuZahl++ }
    $e['gesehen'] = $Heute
    $e['online'] = $true
    [void]$ergebnis.Add($e)
}
$entfernt = 0
foreach ($ref in $alt.Keys) {
    if ($gefunden.ContainsKey($ref)) { continue }
    $a = $alt[$ref]
    $zuletzt = [datetime]::MinValue
    [void][datetime]::TryParse([string]$a['gesehen'], [ref]$zuletzt)
    if (((Get-Date) - $zuletzt).TotalDays -gt $EntfernenNachTagen) { $entfernt++; continue }
    $a['online'] = $false
    [void]$ergebnis.Add($a)
}

$rang = @{ 'hoch' = 0; 'mittel' = 1 }
$sortiert = @($ergebnis | Sort-Object @{ Expression = { [string]$_['gefunden'] }; Descending = $true },
                                      @{ Expression = { $r = $rang[[string]$_['passung']]; if ($null -eq $r) { 2 } else { $r } } },
                                      @{ Expression = { [string]$_['veroeffentlicht'] }; Descending = $true })

# Daten speichern und Seite erzeugen
$plain = foreach ($e in $sortiert) {
    $o = [ordered]@{}
    foreach ($k in @('ref', 'passung', 'titel', 'firma', 'ort', 'km', 'homeoffice', 'profil', 'veroeffentlicht', 'link', 'gefunden', 'gesehen', 'online')) {
        $v = $e[$k]; if ($v -is [psobject]) { $v = $v.psobject.BaseObject }; $o[$k] = $v
    }
    [pscustomobject]$o
}
$daten = ConvertTo-Json -InputObject @($plain) -Depth 3 -Compress
[IO.File]::WriteAllText($Datenbank, $daten, $Utf8)
$sicher = $daten.Replace('</', '<\/')
$html = [IO.File]::ReadAllText($Vorlage, $Utf8).Replace('__DATEN__', $sicher).Replace('__STAND__', $Heute)
[IO.File]::WriteAllText($Ausgabe, $html, $Utf8)

Write-Host '  ----------------------------------------------------'
Write-Host ("  Fertig: {0} Stellen in der Liste, davon {1} neu" -f $sortiert.Count, $neuZahl) -ForegroundColor Green
if ($entfernt) { Write-Host "  $entfernt alte Stellen entfernt (länger als $EntfernenNachTagen Tage nicht mehr gefunden)" }
Write-Host "  Seite: $Ausgabe"
