---
name: Pre-Release testen
about: Checkliste für den Test eines Pre-Releases, bevor es für alle freigegeben wird
title: "Test Pre-Release vX.Y.Z+NNN"
---

**Version:** <!-- Link zum Pre-Release -->
**Wichtigste Änderungen:** <!-- Was ist neu, worauf besonders achten? -->

> [!WARNING]
> **Vor der Installation synchronisieren.** Unter Android lässt sich danach keine ältere Version mehr darüber installieren. Beim Deinstallieren gehen alle lokalen Daten verloren, auch noch nicht synchronisierte.

## Testgeräte

| Getestet von | Gerät | Betriebssystem | Vorherige App-Version | Ergebnis |
|---|---|---|---|---|
| | | | | |
| | | | | |

Möglichst abdecken: ein älteres und ein aktuelles Android-Gerät sowie ein Windows-Gerät.

## Android und Windows

- [ ] **Update:** Über die vorhandene Version installiert, Anmeldung und lokale Daten sind noch da
- [ ] **Neuinstallation:** App startet ohne alte Daten, Anmeldung und erste Synchronisation funktionieren
- [ ] **Anmeldung:** Abmelden und neu anmelden, online und offline
- [ ] **Synchronisation:** Ecke offline bearbeiten und speichern, danach online gehen: Alle Änderungen sind auf dem Server
- [ ] **Plausibilitätsprüfung:** Fehler und Warnungen erscheinen im Formular, auch nach einer Neuinstallation
- [ ] **Karte:** Karte und Position werden angezeigt, Offline-Kacheln funktionieren ohne Internet
- [ ] **Backup und Export:** Datenbank-Backup und Datei-Export lassen sich speichern

## Nur Android

- [ ] **GPS über Bluetooth (klassisch):** Verbinden, Position empfangen, nach Abbruch neu verbinden
- [ ] **GPS über Bluetooth Low Energy (BLE):** Verbinden, Position empfangen, nach Abbruch neu verbinden
- [ ] **Hintergrund-Sync:** App längere Zeit im Hintergrund, Daten werden trotzdem synchronisiert

## Nur Windows

- [ ] **GPS über die serielle Schnittstelle:** Verbinden und Position empfangen

## Web

Die Web-Version wird erst mit der Freigabe veröffentlicht und muss vorher lokal getestet werden (`flutter run -d chrome`).

- [ ] Anmeldung, Karte und Formular funktionieren

## Gefundene Fehler

Bitte für jeden Fehler ein eigenes Issue anlegen und hier verlinken. Hilfreich sind Gerät, Schritte bis zum Fehler und ein Screenshot.

- 

## Freigabe

- [ ] Alle Punkte getestet oder bewusst ausgelassen (Grund als Kommentar)
- [ ] Keine offenen Fehler, die eine Freigabe verhindern
- [ ] Im Release „Set as a pre-release“ abgewählt und „Set as the latest release“ gesetzt. **Damit geht die Web-Version live und Nutzer erhalten den Update-Hinweis.**
- [ ] Web-Version nach der Freigabe kurz geprüft
