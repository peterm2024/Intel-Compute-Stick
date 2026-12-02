# Intel Compute Stick – „Taschenmesser“

Ein schlankes **Debian 13** für den Intel Compute Stick **STCK1A8LFC** (2015):
ein kleines Notfall-Werkzeug, das man an jeden HDMI-Fernseher steckt und mit
einer Funktastatur bedient. Nach dem Einschalten erscheint direkt ein großes
Startmenü – kein Desktop, keine Anmeldung.

| | |
|---|---|
| **Hardware** | Atom Z3735F (Bay Trail), 1 GB RAM, 8 GB eMMC, microSD, 1× USB 2.0, WLAN RTL8723BS |
| **System** | Debian 13 „trixie“ (amd64), Openbox, rofi-Startmenü |
| **Bedienung** | Tastatur, z. B. Logitech K400+ (Maus optional) |

## Programme im Startmenü (Taste **F1**)

| Eintrag | Programm |
|---|---|
| Internet | Firefox ESR (auf 1 GB RAM getrimmt) |
| Claude | claude.ai in Firefox |
| E-Mail | Claws Mail |
| Kalender | calcurse |
| Schreiben / Tabelle | LibreOffice Writer / Calc (helles Design) |
| Rechner | Qalculate |
| Notizen | Mousepad |
| Signal | Signal Desktop (optional) |
| Passwörter | KeePassXC |
| Terminal / SSH | LXTerminal mit SSH-Client |
| Dateien | PCManFM |
| WLAN einrichten | nmtui (NetworkManager) |
| Lautstärke | pavucontrol |
| System aktualisieren / Neu starten / Ausschalten | |

Außerdem an Bord: `testdisk`, `ddrescue`, `htop`, `ncdu`, PDF-Betrachter `mupdf`.

### Tastenkürzel

| Taste | Funktion |
|---|---|
| F1 / Windows+Leertaste | Startmenü |
| Alt+Tab | zwischen Programmen wechseln |
| Alt+F4 | Programm schließen |
| Strg+Alt+T | Terminal |
| F11 | Vollbild |

---

## Installation

Dauer insgesamt etwa 1,5–2 Stunden, die meiste Zeit wartet man.
Man braucht: eine **microSD-Karte (≥ 2 GB)**, einen PC mit Kartenleser und WLAN-Zugang.

> Der einzige USB-Port des Sticks ist durch den Tastatur-Empfänger belegt –
> deshalb wird vom **microSD-Slot** installiert.

### 1. SD-Karte vorbereiten

1. Debian-ISO laden: `debian-13.x.x-amd64-netinst.iso` von
   <https://www.debian.org/download>
   (das normale amd64-Image bringt den Bootloader für das 32-Bit-UEFI des Sticks schon mit).
2. Mit **Rufus** auf die SD-Karte schreiben → bei „ISOHybrid-Abbild erkannt“
   **„Im DD-Abbild-Modus schreiben“** wählen.
   > ⚠ Nicht den ISO-Modus nehmen: Dann bootet die Karte zwar, aber der Installer
   > findet sein Medium nicht („Installationsmedium konnte nicht eingebunden werden“).
3. Bietet Windows danach das Formatieren an → **Abbrechen**.

### 2. Debian installieren

1. Karte in den Stick, einschalten, dabei **F10** drücken → Bootmenü.
2. Eintrag **„UEFI : Hard Drive : PART 0 : OS Bootloader“** wählen (das ist die SD-Karte) → **Install** (Textmodus, läuft flüssiger als „Graphical install“).
3. Sprache Deutsch, Tastatur Deutsch, WLAN auswählen und Passwort eingeben.
4. **Root-Passwort leer lassen** → der eigene Benutzer bekommt automatisch `sudo`.
5. **Partitionierung:** „Geführt – vollständige Festplatte verwenden“.
   Es wird nur **ein** Laufwerk angezeigt (ca. **7,7 GB**, „MMC S10008“) – das ist die eMMC.
   Die SD-Karte ist ausgeblendet, weil der Installer gerade von ihr läuft.
   Der Name (`mmcblk1`/`mmcblk2`) wechselt von Start zu Start, maßgeblich ist die Größe.
   → „Alle Dateien auf eine Partition“ → Änderungen schreiben: **Ja**.
6. **Softwareauswahl:** alles abwählen außer **„SSH server“** und **„Standard-Systemwerkzeuge“** (Leertaste).
7. Fragt der Installer nach GRUB im „Wechselmedienpfad“ → **Ja**.
8. Am Ende SD-Karte ziehen, **Weiter**.

Der Schritt „Software auswählen und installieren“ dauert auf der langsamen eMMC
gut eine Stunde. Wirkt die Tastatur danach tot: Empfänger kurz ab- und wieder anstecken.

### 3. Einrichtungsskript ausführen (vom PC aus)

Am Stick einmal anmelden, dann geht alles Weitere bequem per SSH vom PC
(PowerShell; `peter` durch den eigenen Benutzer ersetzen):

```powershell
scp taschenmesser-setup.sh peter@taschenmesser:
ssh peter@taschenmesser
```
```bash
sudo bash taschenmesser-setup.sh
sudo reboot
```

Klappt der Name `taschenmesser` nicht, am Stick mit `ip -4 a` die IP-Adresse nachsehen.

Das Skript fragt nach Signal und installiert dann etwa 20–40 Minuten.
Bricht das WLAN zwischendurch ab, versucht es jedes Paket einzeln erneut;
was trotzdem fehlt, steht in `/root/taschenmesser-fehlend.txt`.
Man kann es jederzeit einfach **noch einmal starten**.

Nach dem Neustart startet der Stick direkt ins Startmenü.

> Hinweis: Am Ende übergibt das Skript das WLAN vom Debian-Installer an den
> NetworkManager. Danach kann sich die IP-Adresse ändern – deshalb per Name verbinden.

---

## Was das Skript einstellt

- **Automatische Anmeldung** auf tty1 und Start von Openbox mit Leiste (tint2), WLAN- und Lautstärke-Symbol
- **Startmenü** (`~/.local/bin/startmenue`, rofi) mit großer Schrift für den Fernseher
- **zram**: komprimierter Auslagerungsspeicher (wirkt wie ~1,5 GB RAM), Systemprotokoll auf 50 MB begrenzt
- **Firefox** systemweit getrimmt über `/usr/lib/firefox-esr/taschenmesser.cfg`:
  ein Inhaltsprozess statt Site-Isolation (Fission aus), kein Prefetch, keine Telemetrie/Pocket,
  kein Autoplay, VA-API für H.264. Werte sind Vorgaben und lassen sich in `about:config` ändern.
- **LibreOffice** startet hell (`GTK_THEME=Adwaita`), der Rest ist dunkel
- **Schrift** 96 dpi / DejaVu Sans 10 – damit passen auch große Dialoge auf 1280×720
- **WLAN** wird vom NetworkManager verwaltet (Hotspots über „WLAN einrichten“ wählbar)

## Tipps & Fehlerbehebung

| Problem | Lösung |
|---|---|
| Stick friert gelegentlich ein | Bekanntes Bay-Trail-Problem: in `/etc/default/grub` bei `GRUB_CMDLINE_LINUX_DEFAULT` `intel_idle.max_cstate=1` ergänzen, dann `sudo update-grub` |
| Bild am TV abgeschnitten | Am Fernseher Bildformat „Just Scan“ / „PC“ (Overscan aus) |
| Netzwerk-Symbol mit rotem X | WLAN läuft noch über `/etc/network/interfaces` – Skript erneut starten oder F1 → WLAN einrichten |
| Nur 1280×720 | Liegt am angeschlossenen Gerät (z. B. HDMI-Capture-Adapter). An einem Full-HD-TV wird automatisch 1920×1080 verwendet |
| `about:support` zeigt „Fission-Fenster 1/1“ | Firefox-Trimmung greift nicht: prüfen, ob `/usr/lib/firefox-esr/taschenmesser.cfg` existiert, Firefox ganz schließen und neu starten |
| YouTube ruckelt | Grafikchip kann nur H.264 → Firefox-Erweiterung „enhanced-h264ify“ |
| Speicher voll | `df -h /` prüfen; eigene Dateien auf eine microSD legen |
| Signal einrichten | Beim ersten Start QR-Code mit dem Handy scannen (Signal → Einstellungen → Gekoppelte Geräte) |

Updates: ab und zu einschalten und im Menü **„System aktualisieren“** wählen.
