# Stellensuche

Ein kleines Windows-Programm, das die **Jobbörse der Bundesagentur für Arbeit** nach deinen Suchbegriffen durchsucht und die Treffer als übersichtliche **Seite im Browser** anzeigt. Dort kannst du sie filtern, sortieren und mit Status und Notizen versehen.

Gesucht wird gleichzeitig:
- **im Umkreis deines Ortes**, egal ob Büro, hybrid oder Homeoffice, und
- **in ganz Deutschland nach Stellen mit Homeoffice**.

Du musst nichts installieren und brauchst kein Konto. Deine Daten bleiben auf deinem Rechner.

---

## Voraussetzungen

- Windows 10 oder 11 (PowerShell ist dort schon eingebaut)
- Internetverbindung

## Installation

1. Oben auf dieser Seite **Code → Download ZIP** wählen oder unter **Releases** die neueste ZIP-Datei herunterladen.
2. ZIP-Datei entpacken: Rechtsklick → *Alle extrahieren*. Die Ordnerstruktur nicht verändern.

> **Falls Windows den Start blockiert:** Bei Dateien aus dem Internet zeigt Windows manchmal eine Sicherheitswarnung. Dann *vor* dem Entpacken: Rechtsklick auf die ZIP-Datei → *Eigenschaften* → unten ein Häkchen bei **Zulassen** → *OK*. Danach entpacken.

## Benutzung

1. **`Suchbegriffe.txt`** öffnen (Doppelklick) und anpassen, dann speichern.
2. Doppelklick auf **`Stellen_suchen.bat`**.
3. Nach ein bis zwei Minuten öffnet sich **`Stellenliste.html`** im Browser.

Starte die Suche einfach regelmäßig, zum Beispiel jeden Morgen. Bekannte Stellen bleiben erhalten, neue kommen dazu und sind gelb markiert.

## Suchbegriffe einstellen

In `Suchbegriffe.txt` steht ein Suchbegriff pro Zeile. Begriffe lassen sich in Gruppen ordnen, der Name steht in eckigen Klammern. Zeilen mit `#` am Anfang werden ignoriert.

```
# --- Einstellungen ---
Ort = Hannover
Umkreis km = 50
Tage zurück = 30

[Entwicklung]
Softwareentwickler
Java Entwickler

[Test / QA]
Testautomatisierung
Softwaretester
```

| Einstellung | Bedeutung |
|---|---|
| `Ort` | Mittelpunkt für die Suche in der Umgebung |
| `Umkreis km` | Radius um den Ort in Kilometern |
| `Tage zurück` | nur Stellen, die in diesem Zeitraum veröffentlicht wurden (höchstens 100) |

## Die Ergebnisseite

- Ein **Klick auf den Titel** öffnet die Stellenanzeige bei der Arbeitsagentur.
- **Filter:** Raum um deinen Ort oder Homeoffice bundesweit, Passung, Gruppe, Volltextsuche, nur neue Stellen.
- Ein **Klick auf eine Spaltenüberschrift** sortiert die Liste.
- **Status** (interessant, beworben, passt nicht) und **Notizen** trägst du direkt in der Zeile ein. Stellen mit „passt nicht“ werden ausgeblendet.
- **Passung:** „hoch“ bedeutet, dass einer deiner Suchbegriffe oder ein typischer IT-Begriff im Titel steht. „mittel“ steht für allgemeine Entwicklerstellen. Praktika, Ausbildung, Werkstudentenstellen und Vertrieb werden aussortiert.

## Gut zu wissen

- **Wo gespeichert wird:** Status und Notizen speichert dein Browser, nicht die Datei. Öffne die Seite deshalb immer im selben Browser.
- **Was entfernt wird:** Stellen, die 30 Tage nicht mehr gefunden wurden, verschwinden aus der Liste.
- **Datenquelle:** Das Programm nutzt die öffentliche Schnittstelle der Jobbörse. Sie ist unter [jobsuche.api.bund.dev](https://jobsuche.api.bund.dev/) dokumentiert. Die Schnittstelle ist kein offiziell zugesichertes Angebot der Bundesagentur für Arbeit und kann sich jederzeit ändern.
- **Feineinstellungen:** Die Wortlisten für die Passung und das Aussortieren stehen oben in `stellensuche/Stellensuche.ps1`. Dort lässt sich auch die bundesweite Homeoffice-Suche abschalten (`$HomeofficeBundesweit`) oder Zeitarbeit ausschließen (`$MitZeitarbeit`).

## Dateien

| Datei | Zweck |
|---|---|
| `Stellen_suchen.bat` | startet die Suche und öffnet danach die Ergebnisseite |
| `Suchbegriffe.txt` | deine Einstellungen und Suchbegriffe |
| `stellensuche/Stellensuche.ps1` | das Programm (PowerShell) |
| `stellensuche/vorlage.html` | Aussehen und Bedienung der Ergebnisseite |

Erzeugt werden beim Lauf `Stellenliste.html` und `stellensuche/stellen_daten.json`. Beide sind persönlich und werden nicht mit hochgeladen.

## Lizenz

MIT. Du darfst das Programm frei nutzen, verändern und weitergeben. Siehe [LICENSE](LICENSE).
