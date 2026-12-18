# Intel Compute Stick – „Taschenmesser“

Ein schlankes **Debian 13** für den Intel Compute Stick **STCK1A8LFC** (2015):
ein kleines Notfall-Werkzeug, das man an jeden HDMI-Fernseher steckt und mit
einer Funktastatur bedient. Nach dem Einschalten erscheint direkt ein großes
Startmenü – kein Desktop, keine Anmeldung.

| | |
|---|---|
| **Hardware** | Atom Z3735F (Bay Trail), 1 GB RAM, 8 GB eMMC, microSD, 1× USB 2.0, WLAN RTL8723BS |
| **System** | Debian 13 „trixie“ (amd64), Openbox, rofi-Startmenü |
| **Bedienung** | Tastatur, z. B. Logitech K400+ (Maus optional) – oder das iPhone mit der App Bluetouch als Tastatur, Touchpad und Fernbedienung ([Layout](#iphone-als-fernbedienung-bluetouch)) |

## Programme im Startmenü (Taste **F1**)

| Eintrag | Programm |
|---|---|
| Internet | Firefox ESR (auf 1 GB RAM getrimmt) |
| Claude | claude.ai in Firefox |
| Video abspielen | Kopierten Link (YouTube u. a.) im Vollbild abspielen – mpv + yt-dlp, ohne Browser |
| Lampe | Bildschirm als farbige Leuchte: ◀ ▶ Farbe (Kerzenlicht … Pink), ▲ ▼ Helligkeit, OK sanfter Farbwechsel, Esc aus |
| Lichtwecker | Wecker mit simuliertem Sonnenaufgang (15–60 Min., optional Radio, das langsam lauter wird) und Einschlafen mit Sonnenuntergang (Radio wird leiser, danach Stick aus oder Bildschirm schwarz). **Der Fernseher muss dafür anbleiben** – der Stick kann ihn nicht einschalten (kein HDMI-CEC); Auto-Standby des Fernsehers ausschalten |
| Kamera | USB-Webcam mit guvcview: Livebild, **I** = Foto, **V** = Video an/aus (mit Ton, wenn die Kamera ein Mikrofon hat); Blitz und „● Aufnahme“ als Rückmeldung. Speichert auf die SD-Karte (`~/SD/Fotos`, `~/SD/Videos`), ohne Karte in `~/Bilder` und `~/Videos` |
| Radio | Webradio: eigene Senderliste, Sendersuche über radio-browser.info, zeigt den laufenden Titel |
| VLC Mediaplayer | Videos und Musik von SD-Karte, USB oder Netzwerk abspielen – mit Menüs, Playlisten und Untertiteln |
| YouTube suchen | Trefferliste mit Vorschaubild, Kanal, Länge, Alter und Aufrufen; nach dem Video zurück zur Liste |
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
| Bluetooth | bluetoothctl (z. B. iPhone mit „Bluetouch“ als Tastatur/Touchpad) |
| Lautstärke | pavucontrol |
| System aktualisieren / Neu starten / Ausschalten | |

Außerdem an Bord: `testdisk`, `ddrescue`, `htop`, `ncdu`, PDF-Betrachter `mupdf`.

### Tastenkürzel

| Taste | Funktion |
|---|---|
| F1 / Windows+Leertaste | Startmenü |
| Win+Tab | reihum durch alle offenen Programme |
| Win+R / S / L / W / K | Radio · YouTube suchen · Lampe · Lichtwecker · Kamera direkt starten |
| Alt+Tab | zum zuletzt benutzten Programm |
| Alt+F4 | Programm schließen |
| Strg+Alt+T | Terminal |
| F11 | Vollbild |

Im Videoplayer: **Leertaste** Pause · **Pfeiltasten** spulen · **9 / 0** leiser/lauter · **q** beenden.

Lautstärke: **Win+Plus / Win+Minus / Win+M** (stumm) oder die Medientasten der Tastatur.

### iPhone als Fernbedienung (Bluetouch)

Mit der App **Bluetouch** wird das iPhone zu Touchpad, Tastatur und Fernbedienung.
In [`bluetouch/taschenmesser-layout.json`](bluetouch/taschenmesser-layout.json) liegt ein fertiges Layout
(3 × 6 Knöpfe, Import in der App – eigene Layouts erfordern die Pro-/Lifetime-Version):

| | | |
|---|---|---|
| ☰ Menü (F1) | ▲ | ✕ Schließen (Alt+F4) |
| ◀ | OK (Enter) | ▶ |
| ↩ Zurück (Esc) | ▼ | ⇆ Wechseln (Win+Tab) |
| ⇞ Seite hoch | ⏯ Pause (Leertaste) | ⇟ Seite runter |
| 🔉 Leiser | 🔇 Stumm | 🔊 Lauter |
| ⛶ Vollbild (F11) | ⏹ Video beenden | ⌫ Löschen |

Suchbegriffe tippt man am bequemsten im Textfeld der App-Startseite („Enter text and press send“) –
mit iPhone-Tastatur oder Diktat – und schickt sie auf einmal.

### Auslastungsanzeige in der Leiste

`⚙ 36%  ▦ 72%  ⇄ 80M  ♨ 54°` – CPU-Last · belegter Arbeitsspeicher · Auslagerung (zram, nur wenn benutzt) · Temperatur.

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
(PowerShell; `benutzer` durch den eigenen Benutzernamen ersetzen):

```powershell
scp taschenmesser-setup.sh benutzer@taschenmesser:
ssh benutzer@taschenmesser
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

### 4. Optional: Swap-Partition löschen und Platz zurückholen (~745 MB)

Der Debian-Installer legt hinter `/` eine Swap-Partition an. Das Skript schaltet sie ab
(Auslagerung läuft über zram im RAM), die Partition belegt aber weiter Platz.
So wird sie gelöscht und `/` im laufenden Betrieb vergrößert.

Erst prüfen, ob die Aufteilung passt und wie die eMMC heißt (`mmcblk1` oder `mmcblk2`):

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
```

Nur weitermachen, wenn die **letzte** Partition die Swap-Partition ist und direkt auf `/` folgt
(z. B. `p1` = `/boot/efi`, `p2` = `/`, `p3` = `swap`). `mmcblk1` ggf. anpassen:

```bash
sudo apt install -y cloud-guest-utils
sudo sfdisk --delete /dev/mmcblk1 3
sudo growpart /dev/mmcblk1 2       # meldet "pt_resize failed" – normal, weil / auf der eMMC läuft
sudo sfdisk -l /dev/mmcblk1        # Kontrolle: p3 weg, p2 reicht bis ans Ende, Start von p2 unverändert
sudo reboot
```

Nach dem Neustart (Name der eMMC erneut mit `lsblk` prüfen):

```bash
sudo resize2fs /dev/mmcblk1p2
df -h /
```

---

### SD-Karte als Speicher (optional)

Fotos und Videos schonen die eMMC, wenn sie auf einer microSD-Karte landen (FAT32, dann am PC direkt lesbar).
Einmal pro Karte (`mmcblk2` ggf. anpassen, siehe `lsblk -f`):

```bash
U=$(sudo blkid -s UUID -o value /dev/mmcblk2p1)
mkdir -p ~/SD
echo "UUID=$U $HOME/SD vfat noauto,nofail,x-systemd.automount,x-systemd.device-timeout=2,uid=1000,gid=1000,umask=022,noatime 0 0" | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo systemctl start "$(systemd-escape -p --suffix=automount "$HOME/SD")"
```

Die Karte wird beim ersten Zugriff eingebunden; ohne Karte startet der Stick normal.

## Was das Skript einstellt

- **Automatische Anmeldung** auf tty1 und Start von Openbox mit Leiste (tint2), WLAN- und Lautstärke-Symbol
- **Startmenü** (`~/.local/bin/startmenue`, rofi) mit großer Schrift für den Fernseher, zweispaltig (Pfeiltasten links/rechts wechseln die Spalte)
- **zram** mit 100 % des RAM: komprimierte Auslagerung (~3:1) statt Swap auf der eMMC
- **eMMC schonen** (sie verschleißt bei Dauerschreiben):
  Swap-Partition aus · `/` mit `noatime,commit=60` · Systemprotokoll nur im RAM ·
  Firefox ohne Festplatten-Cache · `/tmp` liegt bei Debian 13 ohnehin im RAM · wöchentliches TRIM.
  Nachmessen: `awk '{printf "%.1f MB\n", $7*512/1048576}' /sys/block/mmcblk1/stat` (seit dem Start geschrieben)
- **Firefox** systemweit getrimmt über `/usr/lib/firefox-esr/taschenmesser.cfg`:
  ein Inhaltsprozess statt Site-Isolation (Fission aus), kein Prefetch, keine Telemetrie/Pocket,
  kein Autoplay, Videopuffer max. 50 MB, VA-API für H.264. Werte sind Vorgaben und lassen sich in `about:config` ändern.
- **Videoplayer** mpv + yt-dlp + Deno (beide direkt von den Projekten, Debian-Pakete sind für YouTube zu alt);
  720p in H.264, damit der Grafikchip dekodiert. Updates laufen über „System aktualisieren“ mit.
  Das Starten eines Videos dauert ein paar Sekunden (yt-dlp löst die YouTube-Schutzmechanismen mit Deno),
  dafür braucht das Abspielen viel weniger RAM als YouTube im Browser.
- **Auslastungsanzeige** in der Leiste (`~/.local/bin/auslastung`, tint2-Executor)
- **Updates ohne Passwort:** „System aktualisieren“ ruft `/usr/local/sbin/taschenmesser-update` auf, das als einziges Programm per sudo ohne Passwort laufen darf (`/etc/sudoers.d/taschenmesser-update`)
- **apt** wiederholt abgebrochene Downloads bis zu 5× (`/etc/apt/apt.conf.d/80-wiederholen`)
- **LibreOffice** startet hell (`GTK_THEME=Adwaita`), der Rest ist dunkel
- **Bildschirmschoner** gegen Einbrennen: nach 10 Minuten ohne Eingabe wandern Uhrzeit, Datum und – falls das Radio läuft – Sender und Titel langsam über den schwarzen Bildschirm (`~/.local/bin/schoner`, gestartet von `xss-lock`). Nachts (22–7 Uhr) und bei gestelltem Lichtwecker stark gedimmt. Videos halten ihn auf, beim Radio springt er an – der Ton läuft weiter. Jede Taste weckt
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
| YouTube ruckelt im Browser | Lieber F1 → „YouTube suchen“ nehmen. Im Browser hilft die Erweiterung „enhanced-h264ify“ (Grafikchip kann nur H.264) |
| Video startet nicht | Erst „System aktualisieren“ (aktualisiert yt-dlp und Deno), YouTube ändert sich häufig |
| `zramswap` lässt sich nicht neu starten („Argument ist ungültig“) | Nie bei belegter Auslagerung neu starten. Lösung: `sudo reboot` |
| Gastnetz: Stick per SSH nicht erreichbar | Gastnetze sind vom Heimnetz getrennt – für SSH ins normale WLAN wechseln |
| Bluetooth-Gerät koppeln | F1 → Bluetooth: `power on`, `scan on` – sobald das Gerät erscheint `scan off`, dann `pair`, `trust`, `connect` mit seiner Adresse |
| Zeiger mit Bluetouch viel zu schnell | In der Bluetouch-App die Zeigergeschwindigkeit herunterstellen (z. B. von 11 auf 3) |
| iPhone (Bluetouch) zeigt „verbunden“, aber nichts kommt an | Auf dem iPhone Bluetooth kurz aus- und wieder einschalten |
| WLAN bricht beim Bluetooth-Suchen ab | WLAN und Bluetooth teilen sich eine Antenne – Suche kurz halten, Kopplung am besten direkt am Stick statt per SSH |
| WLAN fehlt in der Liste | Der WLAN-Chip kann nur 2,4 GHz, reine 5-GHz-Netze erscheinen nicht |
| Speicher voll | `df -h /` prüfen; eigene Dateien auf eine microSD legen |
| Signal einrichten | Beim ersten Start QR-Code mit dem Handy scannen (Signal → Einstellungen → Gekoppelte Geräte) |

Updates: ab und zu einschalten und im Menü **„System aktualisieren“** wählen.

## Lizenz

[MIT](LICENSE) – frei verwendbar und anpassbar. Benutzung auf eigene Gefahr.
