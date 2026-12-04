#!/bin/bash
# =====================================================================
#  "Taschenmesser" – Einrichtung für Intel Compute Stick (Debian 13)
#
#  Voraussetzung: Debian 13 "trixie" Minimalinstallation
#                 (OHNE Desktop, nur "SSH-Server" + "Standard-Systemwerkzeuge")
#  Aufruf:        sudo bash taschenmesser-setup.sh
#
#  Ergebnis: Der Stick startet ohne Passwortabfrage direkt in eine
#            schlanke Oberfläche mit großem Startmenü (Taste F1).
#
#  Das Skript kann gefahrlos mehrfach laufen (z. B. nach einem
#  Verbindungsabbruch): Es macht einfach dort weiter, wo es war.
#
#  Lizenz: MIT (siehe LICENSE)
# =====================================================================
set -u

if [ "$(id -u)" -ne 0 ]; then
  echo "Bitte mit sudo starten:   sudo bash $0"
  exit 1
fi

# Benutzer: der, der sudo aufgerufen hat – sonst der erste normale Benutzer
BENUTZER="${SUDO_USER:-}"
if [ -z "$BENUTZER" ] || [ "$BENUTZER" = "root" ]; then
  BENUTZER="$(getent passwd 1000 | cut -d: -f1)"
fi
if [ -z "$BENUTZER" ]; then
  echo "Kein normaler Benutzer gefunden (UID 1000). Abbruch."
  exit 1
fi
HEIM="$(getent passwd "$BENUTZER" | cut -d: -f6)"
ARCH="$(dpkg --print-architecture)"

frage() {  # frage "Text"  -> 0 bei Ja   (liest von der Tastatur, auch wenn das Skript per Pipe kommt)
  local a=""
  read -r -p "$1 [j/N] " a </dev/tty || true
  [[ "$a" =~ ^[jJyY] ]]
}

echo "=============================================="
echo " Taschenmesser-Einrichtung für Benutzer: $BENUTZER"
echo "=============================================="
SIGNAL=nein
if [ "$ARCH" = "amd64" ]; then
  frage "Signal Desktop installieren? (~370 MB, braucht viel RAM, Kopplung mit Handy nötig)" && SIGNAL=ja
else
  echo "Hinweis: 32-Bit-System – Signal Desktop ist nicht verfügbar."
fi
SSHSERVER=ja
if ! dpkg -s openssh-server >/dev/null 2>&1; then
  frage "SSH-Server einschalten (Stick vom PC aus per SSH bedienbar)?" || SSHSERVER=nein
fi

# ---------------------------------------------------------------------
# Paketquellen: non-free-firmware für WLAN (Realtek RTL8723BS)
# ---------------------------------------------------------------------
if [ -f /etc/apt/sources.list ] && grep -q "^deb " /etc/apt/sources.list \
   && ! grep -q "non-free-firmware" /etc/apt/sources.list; then
  sed -i -E 's/^(deb(-src)? .* main)(.*)$/\1 contrib non-free non-free-firmware/' /etc/apt/sources.list
fi

# WLAN auf dem Stick ist wackelig: Downloads mehrfach wiederholen (auch später bei Updates)
echo 'Acquire::Retries "5";' > /etc/apt/apt.conf.d/80-wiederholen
APT=(apt-get -y --no-install-recommends)
apt-get update

# Installiert Pakete; schlägt die Sammelinstallation fehl (z. B. WLAN-Abbruch),
# wird jedes Paket einzeln versucht und Fehlendes notiert
installiere() {
  if ! "${APT[@]}" install "$@"; then
    echo ">> Sammelinstallation fehlgeschlagen, versuche einzeln ..."
    for p in "$@"; do
      "${APT[@]}" install "$p" || echo "!! Paket nicht verfügbar: $p" | tee -a /root/taschenmesser-fehlend.txt
    done
  fi
}

echo ">> System, Treiber, Firmware"
installiere sudo firmware-realtek firmware-misc-nonfree intel-microcode i965-va-driver \
  zram-tools polkitd dbus-x11 python3 curl wget gpg unzip xdg-utils locales bluez

echo ">> Grafische Oberfläche"
installiere xserver-xorg-core xserver-xorg-input-libinput xinit x11-xserver-utils \
  x11-xkb-utils openbox rofi tint2 lxterminal pcmanfm \
  network-manager network-manager-gnome \
  pipewire pipewire-pulse wireplumber pavucontrol pasystray \
  fonts-dejavu fonts-noto-core fonts-noto-color-emoji adwaita-icon-theme gnome-themes-extra

echo ">> Programme"
installiere firefox-esr firefox-esr-l10n-de \
  claws-mail claws-mail-i18n claws-mail-vcalendar-plugin calcurse \
  libreoffice-writer libreoffice-calc libreoffice-gtk3 libreoffice-l10n-de \
  qalculate-gtk mousepad mupdf feh \
  openssh-client keepassxc htop ncdu testdisk gddrescue \
  mpv xclip xss-lock python3-tk guvcview vlc

[ "$SSHSERVER" = "ja" ] && installiere openssh-server

if [ "$SIGNAL" = "ja" ]; then
  echo ">> Signal Desktop"
  wget -qO- https://updates.signal.org/desktop/apt/keys.asc | gpg --dearmor --yes \
    -o /usr/share/keyrings/signal-desktop-keyring.gpg
  echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/signal-desktop-keyring.gpg] https://updates.signal.org/desktop/apt xenial main' \
    > /etc/apt/sources.list.d/signal-xenial.list
  apt-get update && installiere signal-desktop
fi

# ---------------------------------------------------------------------
# YouTube ohne Browser: yt-dlp + Deno (direkt von den Projekten – die
# Debian-Pakete sind für YouTube zu alt). Updates über "System aktualisieren".
# ---------------------------------------------------------------------
echo ">> yt-dlp und Deno"
if [ ! -x /usr/local/bin/yt-dlp ]; then
  wget -qO /usr/local/bin/yt-dlp https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp \
    && chmod +x /usr/local/bin/yt-dlp \
    || { rm -f /usr/local/bin/yt-dlp; echo "!! yt-dlp konnte nicht geladen werden" | tee -a /root/taschenmesser-fehlend.txt; }
fi
if [ ! -x /usr/local/bin/deno ] && [ "$ARCH" = "amd64" ]; then
  wget -qO /tmp/deno.zip https://github.com/denoland/deno/releases/latest/download/deno-x86_64-unknown-linux-gnu.zip \
    && unzip -o -q /tmp/deno.zip -d /usr/local/bin \
    || echo "!! Deno konnte nicht geladen werden (YouTube im Videoplayer geht dann nicht)" | tee -a /root/taschenmesser-fehlend.txt
  rm -f /tmp/deno.zip
fi

usermod -aG sudo,netdev,audio,video "$BENUTZER"

# ---------------------------------------------------------------------
# Sparsam mit RAM – und die eMMC schonen (sie verschleißt bei Dauerschreiben)
# ---------------------------------------------------------------------
# komprimierte Auslagerung im RAM (zram, ~3:1) statt Swap auf der eMMC.
# Hinweis: zramswap NICHT bei voller Auslagerung neu starten – dann wandert der
# Inhalt auf andere Swap-Bereiche und das Gerät lässt sich nicht neu anlegen.
cat > /etc/default/zramswap <<'EOF'
ALGO=zstd
PERCENT=100
PRIORITY=100
EOF
systemctl enable zramswap 2>/dev/null
systemctl is-active -q zramswap || systemctl start zramswap 2>/dev/null
echo "vm.swappiness=100" > /etc/sysctl.d/90-zram.conf

# Swap-Partition des Debian-Installers abschalten (Platz zurückholen: siehe README)
if grep -qE '^[^#].*[[:space:]]swap[[:space:]]' /etc/fstab; then
  echo ">> Swap auf der eMMC abschalten"
  for s in $(swapon --noheadings --show=NAME | grep -v zram); do swapoff "$s" || true; done
  sed -i '/^[^#].*[[:space:]]swap[[:space:]]/ s/^/#/' /etc/fstab
  echo "RESUME=none" > /etc/initramfs-tools/conf.d/resume     # sonst 30 s Wartezeit beim Booten
  update-initramfs -u
fi
# CD-Eintrag des Installers (war die SD-Karte) entfernen
sed -i '/^[^#].*\/media\/cdrom/ s/^/#/' /etc/fstab

# Dateisystem: keine Zugriffszeiten schreiben, Schreibvorgänge bündeln (max. 1x/Minute)
grep -q noatime /etc/fstab || \
  sed -i '/^[^#].*[[:space:]]\/[[:space:]].*ext4/ s/errors=remount-ro/noatime,commit=60,errors=remount-ro/' /etc/fstab
systemctl daemon-reload

# Systemprotokoll nur im RAM (geht beim Neustart verloren – für ein Notfallgerät ok)
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/klein.conf <<'EOF'
[Journal]
Storage=volatile
RuntimeMaxUse=30M
EOF

# eMMC wöchentlich trimmen (besserer Verschleißausgleich)
systemctl enable fstrim.timer 2>/dev/null

systemctl enable NetworkManager
systemctl enable bluetooth 2>/dev/null

# ---------------------------------------------------------------------
# Firefox schlank machen (systemweit per Autoconfig, gilt auch für neue Profile)
# Einzelne Werte lassen sich in about:config weiterhin ändern.
# ---------------------------------------------------------------------
rm -f /etc/firefox-esr/taschenmesser.js       # Überbleibsel der ersten Skriptversion
FFDIR=/usr/lib/firefox-esr
if [ -d "$FFDIR" ]; then
  cat > "$FFDIR/defaults/pref/taschenmesser-autoconfig.js" <<'EOF'
pref("general.config.filename", "taschenmesser.cfg");
pref("general.config.obscure_value", 0);
pref("general.config.sandbox_enabled", true);
EOF
  cat > "$FFDIR/taschenmesser.cfg" <<'EOF'
// Taschenmesser: Firefox für 1 GB RAM (erste Zeile muss ein Kommentar sein)
// --- Weniger Prozesse = weniger RAM ---
defaultPref("fission.autostart", false);
defaultPref("dom.ipc.processCount", 1);
defaultPref("dom.ipc.processCount.webIsolated", 1);
defaultPref("dom.ipc.processPrelaunch.enabled", false);
defaultPref("browser.tabs.unloadOnLowMemory", true);
// --- Speicher und Cache ---
defaultPref("browser.cache.memory.capacity", 32768);
defaultPref("browser.cache.disk.enable", false);     // kein Cache auf der eMMC
defaultPref("media.cache_size", 51200);              // Videopuffer (liegt in /tmp = RAM) auf 50 MB
defaultPref("browser.sessionhistory.max_total_viewers", 0);
defaultPref("browser.sessionstore.interval", 60000);
defaultPref("browser.sessionstore.max_tabs_undo", 5);
// --- Nichts im Voraus laden ---
defaultPref("network.prefetch-next", false);
defaultPref("network.dns.disablePrefetch", true);
defaultPref("network.predictor.enabled", false);
defaultPref("browser.urlbar.speculativeConnect.enabled", false);
defaultPref("browser.places.speculativeConnect.enabled", false);
// --- Animationen aus ---
defaultPref("toolkit.cosmeticAnimations.enabled", false);
defaultPref("general.smoothScroll", false);
defaultPref("ui.prefersReducedMotion", 1);
// --- Hintergrunddienste und Werbung aus ---
defaultPref("extensions.pocket.enabled", false);
defaultPref("browser.newtabpage.enabled", false);
defaultPref("browser.newtabpage.activity-stream.feeds.topsites", false);
defaultPref("browser.newtabpage.activity-stream.feeds.section.topstories", false);
defaultPref("browser.discovery.enabled", false);
defaultPref("extensions.htmlaboutaddons.recommendations.enabled", false);
defaultPref("datareporting.healthreport.uploadEnabled", false);
defaultPref("datareporting.policy.dataSubmissionEnabled", false);
defaultPref("toolkit.telemetry.enabled", false);
defaultPref("app.shield.optoutstudies.enabled", false);
defaultPref("accessibility.force_disabled", 1);
// --- Kein automatisches Abspielen von Videos ---
defaultPref("media.autoplay.default", 5);
// --- Video-Hardwarebeschleunigung (H.264 über i965-va-driver) ---
defaultPref("media.ffmpeg.vaapi.enabled", true);
// --- Start mit leerer Seite ---
defaultPref("browser.startup.homepage", "about:blank");
EOF
fi

# ---------------------------------------------------------------------
# Automatische Anmeldung auf tty1 und Start der Oberfläche
# ---------------------------------------------------------------------
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf <<EOF
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin $BENUTZER --noclear %I \$TERM
EOF

cat > "$HEIM/.bash_profile" <<'EOF'
[ -f ~/.bashrc ] && . ~/.bashrc
if [ -z "${DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
  exec startx -- -nolisten tcp >/dev/null 2>&1
fi
EOF

cat > "$HEIM/.xinitrc" <<'EOF'
exec openbox-session
EOF

# Schrift: normale 96 dpi, damit auch große Dialoge (z. B. LibreOffice-Optionen)
# bei 1280x720 auf den Schirm passen. Das Startmenü hat eine eigene, große Schrift.
cat > "$HEIM/.Xresources" <<'EOF'
Xft.dpi: 96
Xft.antialias: true
Xft.hinting: true
Xft.hintstyle: hintslight
EOF

mkdir -p "$HEIM/.config/gtk-3.0"
cat > "$HEIM/.config/gtk-3.0/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Adwaita
gtk-font-name=DejaVu Sans 10
gtk-application-prefer-dark-theme=1
EOF

# ---------------------------------------------------------------------
# Openbox: Autostart und Tastenkürzel
# ---------------------------------------------------------------------
mkdir -p "$HEIM/.config/openbox"
cat > "$HEIM/.config/openbox/autostart" <<'EOF'
xrdb -merge ~/.Xresources
setxkbmap de
# Bildschirmschoner gegen Einbrennen: nach 10 Minuten ohne Eingabe wandern Uhr,
# Datum und ggf. Radiosender langsam über den schwarzen Bildschirm.
# Videos (mpv, Firefox) halten ihn automatisch auf; Signal bleibt an (kein DPMS),
# damit der Fernseher nicht "Kein Signal" meldet. Jede Taste weckt.
xset s blank; xset s 600 600; xset -dpms
xss-lock -- ~/.local/bin/schoner &   # wandernde Uhr statt schwarzem Bild
feh --bg-fill /usr/share/images/desktop-base/default 2>/dev/null || xsetroot -solid "#1e2430"
tint2 &
nm-applet &
pasystray &
sleep 1 && ~/.local/bin/startmenue &
EOF

cp /etc/xdg/openbox/rc.xml "$HEIM/.config/openbox/rc.xml"
python3 - "$HEIM/.config/openbox/rc.xml" <<'PYEOF' 2>/dev/null || true
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
tasten = """
  <keybind key="F1"><action name="Execute"><command>~/.local/bin/startmenue</command></action></keybind>
  <keybind key="W-space"><action name="Execute"><command>~/.local/bin/startmenue</command></action></keybind>
  <keybind key="C-A-t"><action name="Execute"><command>lxterminal</command></action></keybind>
  <keybind key="F11"><action name="ToggleFullscreen"/></keybind>
  <keybind key="W-Up"><action name="ToggleMaximize"/></keybind>
  <keybind key="W-Tab"><action name="NextWindow"><linear>yes</linear><dialog>none</dialog><bar>no</bar></action></keybind>
  <keybind key="W-r"><action name="Execute"><command>~/.local/bin/radio</command></action></keybind>
  <keybind key="W-s"><action name="Execute"><command>~/.local/bin/ytsuche</command></action></keybind>
  <keybind key="W-l"><action name="Execute"><command>~/.local/bin/lampe</command></action></keybind>
  <keybind key="W-w"><action name="Execute"><command>~/.local/bin/lichtwecker</command></action></keybind>
  <keybind key="W-k"><action name="Execute"><command>~/.local/bin/kamera</command></action></keybind>
"""
# Lautstärke: Win+Plus/Minus/M, Medientasten der K400+ und der Bluetouch-Fernbedienung
laut  = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"
leise = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
stumm = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
for keys, cmd in (("W-plus W-KP_Add XF86AudioRaiseVolume", laut),
                  ("W-minus W-KP_Subtract XF86AudioLowerVolume", leise),
                  ("W-m XF86AudioMute", stumm)):
    for k in keys.split():
        tasten += f'  <keybind key="{k}"><action name="Execute"><command>{cmd}</command></action></keybind>\n'

s = s.replace("<keyboard>", "<keyboard>" + tasten, 1)
# neue Fenster automatisch maximieren (TV-Betrieb)
regel = """<application class="*"><maximized>yes</maximized><decor>yes</decor></application>"""
s = s.replace("<applications>", "<applications>\n  " + regel, 1)
# guvcview: Einstellungsfenster minimiert starten, damit das Livebild vorne ist
s = s.replace(regel, regel + '\n  <application title="Guvcview"><maximized>no</maximized><iconic>yes</iconic></application>', 1)
open(p, "w", encoding="utf-8").write(s)
PYEOF

# ---------------------------------------------------------------------
# Das Startmenü (große Schrift, nur Tastatur nötig)
# ---------------------------------------------------------------------
mkdir -p "$HEIM/.local/bin" "$HEIM/.config/rofi"
cat > "$HEIM/.config/rofi/config.rasi" <<'EOF'
configuration { font: "DejaVu Sans 20"; show-icons: false; }
@theme "Arc-Dark"
window { width: 75%; }
listview { columns: 2; lines: 13; }
EOF

cat > "$HEIM/.local/bin/startmenue" <<'EOF'
#!/bin/bash
# Einträge: "Anzeigename|Befehl"
# LibreOffice läuft hell (GTK_THEME=Adwaita), alles andere im dunklen TV-Design.
EINTRAEGE=(
  "🌐  Internet (Firefox)|firefox-esr"
  "🤖  Claude (im Browser)|firefox-esr https://claude.ai"
  "▶  Video abspielen (Link)|~/.local/bin/video"
  "🔎  YouTube suchen|~/.local/bin/ytsuche"
  "🎬  VLC Mediaplayer|vlc"
  "📻  Radio|~/.local/bin/radio"
  "💡  Lampe|~/.local/bin/lampe"
  "⏰  Lichtwecker|~/.local/bin/lichtwecker"
  "📷  Kamera|~/.local/bin/kamera"
  "✉  E-Mail (Claws Mail)|claws-mail"
  "📅  Kalender (calcurse)|lxterminal -e calcurse"
  "📝  Schreiben (LibreOffice Writer)|env GTK_THEME=Adwaita libreoffice --writer"
  "📊  Tabelle (LibreOffice Calc)|env GTK_THEME=Adwaita libreoffice --calc"
  "🧮  Rechner (Qalculate)|qalculate-gtk"
  "🗒  Notizen (Texteditor)|mousepad"
  "💬  Signal|signal-desktop"
  "🔑  Passwörter (KeePassXC)|keepassxc"
  "🖥  Terminal / SSH|lxterminal"
  "📁  Dateien|pcmanfm"
  "📶  WLAN einrichten|lxterminal -e nmtui"
  "🔵  Bluetooth|lxterminal -e bluetoothctl"
  "🔊  Lautstärke|pavucontrol"
  "⬆  System aktualisieren|lxterminal -e bash -c 'sudo /usr/local/sbin/taschenmesser-update; read -p \"Fertig – Enter drücken\"'"
  "🔁  Neu starten|systemctl reboot"
  "⏻  Ausschalten|systemctl poweroff"
)
# Signal ausblenden, wenn nicht installiert
command -v signal-desktop >/dev/null || EINTRAEGE=("${EINTRAEGE[@]/*Signal|signal-desktop/}")

AUSWAHL=$(printf '%s\n' "${EINTRAEGE[@]}" | grep -v '^$' | cut -d'|' -f1 \
          | rofi -dmenu -i -p "Taschenmesser" -no-custom)
[ -z "$AUSWAHL" ] && exit 0
for e in "${EINTRAEGE[@]}"; do
  if [ "${e%%|*}" = "$AUSWAHL" ]; then
    eval "${e#*|}" &
    exit 0
  fi
done
EOF
chmod +x "$HEIM/.local/bin/startmenue"

# ---------------------------------------------------------------------
# Videoplayer: Link abspielen und YouTube durchsuchen (mpv + yt-dlp)
# ---------------------------------------------------------------------
mkdir -p "$HEIM/.config/mpv"
cat > "$HEIM/.config/mpv/mpv.conf" <<'EOF'
# Taschenmesser: Videos sparsam abspielen (720p H.264 -> Grafikchip dekodiert)
fs=yes
force-window=immediate
hwdec=vaapi
ytdl-format=bestvideo[height<=720][vcodec^=avc1]+bestaudio/best[height<=720]/best
demuxer-max-bytes=50MiB
demuxer-max-back-bytes=10MiB
EOF

cat > "$HEIM/.local/bin/video" <<'EOF'
#!/bin/bash
# Spielt einen Video-Link (YouTube u. a.) im Vollbild ab.
# Ein vorher kopierter Link wird automatisch eingesetzt.
LINK=$(xclip -o -selection clipboard 2>/dev/null | head -1)
case "$LINK" in http*) ;; *) LINK="" ;; esac
LINK=$(printf '' | rofi -dmenu -p "Video-Link" -filter "$LINK" -l 0)
[ -z "$LINK" ] && exit 0
mpv "$LINK" || rofi -e "Video konnte nicht abgespielt werden."
EOF

cat > "$HEIM/.local/bin/ytsuche" <<'EOF'
#!/bin/bash
# YouTube durchsuchen und im Videoplayer abspielen – ohne Browser.
# Trefferliste mit Vorschaubild, Kanal, Länge, Alter und Aufrufen.
# Nach dem Video erscheint wieder die Trefferliste; Esc beendet.
EINGABE='window { width: 80%; }'
LISTE_THEMA='window { width: 90%; } listview { lines: 6; } element-icon { size: 4em; } element-text { vertical-align: 0.5; } * { font: "DejaVu Sans 14"; }'
TMP=/tmp/ytsuche            # liegt im RAM (tmpfs), schont die eMMC
mkdir -p "$TMP"

alter() {   # Unix-Zeit -> "vor 3 Tagen"
  [[ $1 =~ ^[0-9]+$ ]] || return
  local t=$(( ($(date +%s) - $1) / 86400 )) n
  if   (( t < 1 ));   then echo "heute"
  elif (( t < 2 ));   then echo "gestern"
  elif (( t < 31 ));  then echo "vor $t Tagen"
  elif (( t < 365 )); then n=$((t / 30));  ((n > 1)) && echo "vor $n Monaten" || echo "vor 1 Monat"
  else                     n=$((t / 365)); ((n > 1)) && echo "vor $n Jahren"  || echo "vor 1 Jahr"
  fi
}
aufrufe() { # 1234567 -> "1,2 Mio. Aufrufe"
  [[ $1 =~ ^[0-9]+$ ]] || return
  if   (( $1 >= 1000000 )); then awk -v v="$1" 'BEGIN{s=sprintf("%.1f", v/1e6); sub(/\./, ",", s); print s " Mio. Aufrufe"}'
  elif (( $1 >= 1000 ));    then echo "$(( $1 / 1000 )) Tsd. Aufrufe"
  else                           echo "$1 Aufrufe"
  fi
}
esc() { local s=${1//&/\&amp;}; s=${s//</\&lt;}; printf '%s' "${s//>/\&gt;}"; }

SUCHE=$(printf '' | rofi -dmenu -p "YouTube suchen" -l 0 -theme-str "$EINGABE")
[ -z "$SUCHE" ] && exit 0

rofi -e "Suche: $SUCHE …" -theme-str "$EINGABE" &
HINWEIS=$!
T=$'\t'
mapfile -t ROH < <(yt-dlp --flat-playlist --no-warnings --extractor-args "youtubetab:approximate_date" \
  --print "%(id)s$T%(title)s$T%(channel)s$T%(duration_string)s$T%(timestamp)s$T%(view_count)s" \
  "ytsearch20:$SUCHE" 2>/dev/null)

if [ ${#ROH[@]} -eq 0 ]; then
  kill "$HINWEIS" 2>/dev/null
  rofi -e "Nichts gefunden – oder keine Internetverbindung." -theme-str "$EINGABE"
  exit 1
fi

# Vorschaubilder parallel laden (je ~15 KB)
rm -f "$TMP"/*.jpg
IDS=() PIDS=()
for z in "${ROH[@]}"; do
  id=${z%%"$T"*}; IDS+=("$id")
  curl -s -m 10 -o "$TMP/$id.jpg" "https://i.ytimg.com/vi/$id/mqdefault.jpg" & PIDS+=($!)
done
wait "${PIDS[@]}"
kill "$HINWEIS" 2>/dev/null; wait "$HINWEIS" 2>/dev/null

zeilen() {
  local z id titel kanal dauer zeit views info teil
  for z in "${ROH[@]}"; do
    IFS=$T read -r id titel kanal dauer zeit views <<< "$z"
    [ "$dauer" = "NA" ] && dauer="LIVE"
    info=""
    for teil in "$kanal" "$dauer" "$(alter "$zeit")" "$(aufrufe "$views")"; do
      [ -n "$teil" ] && [ "$teil" != "NA" ] && info+="${info:+  ·  }$(esc "$teil")"
    done
    printf '<b>%s</b>\n<span size="smaller" foreground="#9aa4b2">%s</span>\0icon\x1f%s\x1e' \
      "$(esc "$titel")" "$info" "$TMP/$id.jpg"
  done
}

while true; do
  NR=$(zeilen | rofi -dmenu -i -p "Video" -format i -no-custom -markup-rows -show-icons \
                     -sep $'\x1e' -theme-str "$LISTE_THEMA")
  [ -z "$NR" ] && exit 0
  mpv "https://www.youtube.com/watch?v=${IDS[$NR]}" || rofi -e "Video konnte nicht abgespielt werden." -theme-str "$EINGABE"
done
EOF
chmod +x "$HEIM/.local/bin/video" "$HEIM/.local/bin/ytsuche"

# Webradio (Senderverzeichnis radio-browser.info, Senderliste ~/.config/radiosender.txt)
cat > "$HEIM/.local/bin/radio" <<'RADIOEOF'
#!/bin/bash
# Webradio: Lieblingssender abspielen oder neue Sender suchen (radio-browser.info).
# Gefundene Sender landen automatisch in der Senderliste ~/.config/radiosender.txt
LISTE="$HOME/.config/radiosender.txt"
BREIT='window { width: 70%; }'
T=$'\t'

[ -s "$LISTE" ] || cat > "$LISTE" <<'SENDER'
Deutschlandfunk|https://st01.sslstream.dlf.de/dlf/01/128/mp3/stream.mp3
Deutschlandfunk Kultur|https://st02.sslstream.dlf.de/dlf/02/128/mp3/stream.mp3
Bayern 3|https://dispatcher.rndfnk.com/br/br3/live/mp3/mid
BR Klassik|https://dispatcher.rndfnk.com/br/brklassik/live/mp3/mid
Antenne Bayern|https://stream.antenne.de/antenne
SENDER

spiele() {   # spiele "Name" "URL"  – Vollbild mit Sendername und aktuellem Titel
  pkill -f -- "--x11-name=radio" 2>/dev/null
  printf '%s' "$1" > /tmp/radio-sender          # für den Bildschirmschoner
  mpv --x11-name=radio --no-video --force-window=yes --stop-screensaver=no --osd-level=1 --osd-font-size=55 \
      --input-ipc-server=/tmp/radio-mpv.sock \
      --osd-msg1="📻  $1"$'\n\n''${?metadata/by-key/icy-title:${metadata/by-key/icy-title}}' \
      "$2" >/dev/null 2>&1 &
}

suche() {    # Sender bei radio-browser.info suchen -> "Name<TAB>Info<TAB>URL"
  python3 -I - "$1" <<'PY'
import json, random, sys, urllib.parse, urllib.request
q = urllib.parse.quote(sys.argv[1])
daten = []
for host in random.sample(["de1", "de2", "fi1"], 3) + ["all"]:
    try:
        url = (f"https://{host}.api.radio-browser.info/json/stations/search?name={q}"
               "&limit=30&hidebroken=true&order=clickcount&reverse=true")
        req = urllib.request.Request(url, headers={"User-Agent": "taschenmesser/1.0"})
        daten = json.load(urllib.request.urlopen(req, timeout=8))
        break
    except Exception:
        continue
for s in daten:
    name = " ".join(s.get("name", "").replace("|", "/").split())
    teile = [s.get("countrycode", ""), s.get("codec", "")]
    if s.get("bitrate"):
        teile.append(f'{s["bitrate"]} kbit/s')
    if name and s.get("url_resolved"):
        print(f'{name}\t{"  ·  ".join(t for t in teile if t)}\t{s["url_resolved"]}')
PY
}

while true; do
  mapfile -t SENDER < <(grep -v '^[[:space:]]*$' "$LISTE")
  MENUE=()
  pgrep -f -- "--x11-name=radio" >/dev/null && MENUE+=("⏹  Radio aus")
  for s in "${SENDER[@]}"; do MENUE+=("📻  ${s%%|*}"); done
  MENUE+=("🔎  Sender suchen …" "✎  Senderliste bearbeiten")

  WAHL=$(printf '%s\n' "${MENUE[@]}" | rofi -dmenu -i -p "Radio" -no-custom -theme-str "$BREIT")
  case "$WAHL" in
    "")                exit 0 ;;
    "⏹  Radio aus")    pkill -f -- "--x11-name=radio"; continue ;;
    "✎  Senderliste bearbeiten") mousepad "$LISTE" & exit 0 ;;
    "🔎  Sender suchen …")
      SUCHE=$(printf '' | rofi -dmenu -p "Sender suchen" -l 0 -theme-str "$BREIT")
      [ -z "$SUCHE" ] && continue
      rofi -e "Suche: $SUCHE …" -theme-str "$BREIT" & HINWEIS=$!
      mapfile -t TREFFER < <(suche "$SUCHE")
      kill "$HINWEIS" 2>/dev/null; wait "$HINWEIS" 2>/dev/null
      if [ ${#TREFFER[@]} -eq 0 ]; then
        rofi -e "Kein Sender gefunden – oder keine Internetverbindung." -theme-str "$BREIT"; continue
      fi
      NR=$(for t in "${TREFFER[@]}"; do IFS=$T read -r n i _ <<< "$t"; printf '%s   (%s)\n' "$n" "$i"; done \
           | rofi -dmenu -i -p "Sender" -format i -no-custom -theme-str "$BREIT")
      [ -z "$NR" ] && continue
      IFS=$T read -r NAME _ URL <<< "${TREFFER[$NR]}"
      grep -qF "|$URL" "$LISTE" || echo "$NAME|$URL" >> "$LISTE"
      spiele "$NAME" "$URL"; exit 0 ;;
    *)
      for s in "${SENDER[@]}"; do
        [ "📻  ${s%%|*}" = "$WAHL" ] && { spiele "${s%%|*}" "${s#*|}"; exit 0; }
      done ;;
  esac
done
RADIOEOF
chmod +x "$HEIM/.local/bin/radio"

# Bildschirmschoner (von xss-lock gestartet)
cat > "$HEIM/.local/bin/schoner" <<'SCHONEREOF'
#!/usr/bin/python3
# Bildschirmschoner für das Taschenmesser:
# Uhrzeit, Datum und – falls das Radio läuft – Sender und Titel wandern langsam
# über den schwarzen Bildschirm. Schützt vor Einbrennen und erinnert daran,
# dass der Fernseher noch an ist. Jede Taste, Klick oder Mausbewegung beendet ihn.
# Gestartet von xss-lock, wenn das X-Bildschirmschoner-Zeitlimit abläuft.
import json, os, socket, subprocess, time, tkinter as tk

RADIO_SOCKET = "/tmp/radio-mpv.sock"
RADIO_SENDER = "/tmp/radio-sender"
TAGE = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
MONATE = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli",
          "August", "September", "Oktober", "November", "Dezember"]


def radio_titel():
    """Liefert (Sender, Titel) des laufenden Radios oder None."""
    try:
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(0.5)
            s.connect(RADIO_SOCKET)
            s.sendall(b'{"command":["get_property","metadata/by-key/icy-title"]}\n')
            puffer = b""
            ende = time.time() + 0.5
            while time.time() < ende:
                puffer += s.recv(4096)
                for zeile in puffer.decode(errors="ignore").splitlines():
                    try:
                        antwort = json.loads(zeile)
                    except ValueError:
                        continue
                    if "error" in antwort:             # Antwort (keine Ereignismeldung)
                        titel = antwort.get("data") or ""
                        try:
                            sender = open(RADIO_SENDER, encoding="utf-8").read().strip()
                        except OSError:
                            sender = "Radio"
                        return sender, titel
    except OSError:
        return None
    return None


fenster = tk.Tk()
fenster.configure(background="black", cursor="none")
B, H = fenster.winfo_screenwidth(), fenster.winfo_screenheight()
fenster.geometry(f"{B}x{H}+0+0")
fenster.attributes("-fullscreen", True)
fenster.attributes("-topmost", True)
fenster.update_idletasks()

bild = tk.Canvas(fenster, background="black", highlightthickness=0)
bild.pack(fill="both", expand=True)
uhr = bild.create_text(0, 0, anchor="nw", fill="#b8b8b8", font=("DejaVu Sans", -(H // 7), "bold"))
datum = bild.create_text(0, 0, anchor="nw", fill="#8a8a8a", font=("DejaVu Sans", -(H // 22)))
radio = bild.create_text(0, 0, anchor="nw", fill="#6fa8dc", font=("DejaVu Sans", -(H // 24)))

x, y, dx, dy = B * 0.2, H * 0.2, 1, 1
start = time.time()
maus = None
letzter_reset = 0.0


def text_setzen():
    jetzt = time.localtime()
    # nachts (22–7 Uhr) oder bei gestelltem Lichtwecker stark gedimmt
    nacht = jetzt.tm_hour >= 22 or jetzt.tm_hour < 7 or os.path.exists("/tmp/lichtwecker.status")
    bild.itemconfigure(uhr, fill="#3a3a3a" if nacht else "#b8b8b8")
    bild.itemconfigure(datum, fill="#2c2c2c" if nacht else "#8a8a8a")
    bild.itemconfigure(radio, fill="#24384c" if nacht else "#6fa8dc")
    bild.itemconfigure(uhr, text=time.strftime("%H:%M", jetzt))
    bild.itemconfigure(datum, text=f"{TAGE[jetzt.tm_wday]}, {jetzt.tm_mday}. {MONATE[jetzt.tm_mon - 1]}")
    r = radio_titel()
    if r:
        sender, titel = r
        bild.itemconfigure(radio, text=f"♪  {sender}" + (f"\n{titel}" if titel else ""))
    else:
        bild.itemconfigure(radio, text="")
    fenster.after(2000, text_setzen)


def bewegen():
    global x, y, dx, dy, letzter_reset
    # Block aus Uhr, Datum und Radio zusammen bewegen
    b1 = bild.bbox(uhr) or (0, 0, 0, 0)
    hu = b1[3] - b1[1]
    bild.coords(uhr, x, y)
    bild.coords(datum, x + 6, y + hu)
    b2 = bild.bbox(datum) or (0, 0, 0, 0)
    bild.coords(radio, x + 6, y + hu + (b2[3] - b2[1]) + H // 40)
    gesamt = bild.bbox(uhr, datum, radio) or (x, y, x, y)
    breite, hoehe = gesamt[2] - gesamt[0], gesamt[3] - gesamt[1]
    if x + dx < 0 or x + dx + breite > B:
        dx = -dx
    if y + dy < 0 or y + dy + hoehe > H:
        dy = -dy
    x = min(max(0, x + dx), max(0, B - breite))
    y = min(max(0, y + dy), max(0, H - hoehe))
    # X-Bildschirmschoner zurücksetzen, sonst wird nach Ablauf wieder schwarz geschaltet
    if time.time() - letzter_reset > 60:
        subprocess.run(["xset", "s", "reset"], check=False)
        letzter_reset = time.time()
    fenster.after(160, bewegen)


def beenden(_=None):
    fenster.destroy()


def maus_bewegt(e):
    global maus
    if time.time() - start < 1.5:          # Anfangsereignisse ignorieren
        maus = (e.x_root, e.y_root)
        return
    if maus is None:
        maus = (e.x_root, e.y_root)
    elif abs(e.x_root - maus[0]) + abs(e.y_root - maus[1]) > 15:
        beenden()


fenster.bind("<Key>", beenden)
fenster.bind("<Button>", beenden)
fenster.bind("<Motion>", maus_bewegt)
fenster.focus_force()


def tastatur_fangen():
    try:
        fenster.grab_set_global()   # alle Eingaben gehen an den Bildschirmschoner
    except tk.TclError:
        fenster.after(500, tastatur_fangen)


fenster.after(300, tastatur_fangen)
text_setzen()
bewegen()
fenster.mainloop()
SCHONEREOF
chmod +x "$HEIM/.local/bin/schoner"

# Lampe: Bildschirm als farbige Leuchte (◀▶ Farbe, ▲▼ Helligkeit, OK Farbwechsel)
cat > "$HEIM/.local/bin/lampe" <<'LAMPEEOF'
#!/usr/bin/python3
# Lampe: der ganze Bildschirm leuchtet in einer Farbe.
#   ◀ / ▶      Farbe wechseln
#   ▲ / ▼      heller / dunkler
#   OK (Enter) Farbwechsel-Modus an/aus (sanftes Durchlaufen aller Farben)
#   Esc oder q Lampe aus
# Farbe und Helligkeit werden beim Beenden gemerkt.
import colorsys, json, os, subprocess, time, tkinter as tk

SPEICHER = os.path.expanduser("~/.config/lampe.json")
FARBEN = [  # Name, (R, G, B)
    ("Kerzenlicht", (255, 147, 41)),
    ("Warmweiß",    (255, 197, 143)),
    ("Neutralweiß", (255, 241, 224)),
    ("Kaltweiß",    (235, 245, 255)),
    ("Rot",         (255, 30, 20)),
    ("Orange",      (255, 110, 0)),
    ("Gelb",        (255, 220, 0)),
    ("Grün",        (40, 220, 60)),
    ("Türkis",      (0, 210, 200)),
    ("Blau",        (30, 80, 255)),
    ("Violett",     (150, 50, 255)),
    ("Pink",        (255, 60, 170)),
]
STUFEN = [5, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100]   # Helligkeit in Prozent

try:
    zustand = json.load(open(SPEICHER, encoding="utf-8"))
except (OSError, ValueError):
    zustand = {}
farbe = min(max(int(zustand.get("farbe", 1)), 0), len(FARBEN) - 1)
stufe = min(max(int(zustand.get("stufe", 7)), 0), len(STUFEN) - 1)
wechsel = bool(zustand.get("wechsel", False))
farbton = 0.0
letzter_reset = 0.0

fenster = tk.Tk()
fenster.configure(cursor="none")
B, H = fenster.winfo_screenwidth(), fenster.winfo_screenheight()
fenster.geometry(f"{B}x{H}+0+0")
fenster.attributes("-fullscreen", True)
fenster.attributes("-topmost", True)
flaeche = tk.Canvas(fenster, highlightthickness=0)
flaeche.pack(fill="both", expand=True)
hinweis = flaeche.create_text(B // 2, H - H // 10, fill="black", font=("DejaVu Sans", -(H // 22)), text="")
hinweis_bis = 0.0


def hex_farbe(rgb, prozent):
    return "#%02x%02x%02x" % tuple(round(c * prozent / 100) for c in rgb)


def anzeigen():
    """Fläche einfärben und kurz Farbname + Helligkeit einblenden."""
    if wechsel:
        rgb = tuple(round(c * 255) for c in colorsys.hsv_to_rgb(farbton, 0.9, 1.0))
        name = "Farbwechsel"
    else:
        name, rgb = FARBEN[farbe]
    prozent = STUFEN[stufe]
    flaeche.configure(background=hex_farbe(rgb, prozent))
    # Schrift: hell auf dunklem, dunkel auf hellem Grund
    hell = sum(c * prozent / 100 for c in rgb) / 3 > 110
    flaeche.itemconfigure(hinweis, fill="#202020" if hell else "#d0d0d0")
    return name, prozent


def melden():
    global hinweis_bis
    name, prozent = anzeigen()
    flaeche.itemconfigure(hinweis, text=f"{name}  ·  {prozent} %")
    hinweis_bis = time.time() + 2.5


def taste(e):
    global farbe, stufe, wechsel
    k = e.keysym
    if k in ("Escape", "q", "Q", "BackSpace"):
        beenden()
        return
    if k == "Right":
        wechsel = False
        farbe = (farbe + 1) % len(FARBEN)
    elif k == "Left":
        wechsel = False
        farbe = (farbe - 1) % len(FARBEN)
    elif k in ("Up", "Prior", "plus", "KP_Add"):
        stufe = min(stufe + 1, len(STUFEN) - 1)
    elif k in ("Down", "Next", "minus", "KP_Subtract"):
        stufe = max(stufe - 1, 0)
    elif k in ("Return", "KP_Enter", "space"):
        wechsel = not wechsel
    else:
        return
    melden()


def takt():
    global farbton, letzter_reset
    if wechsel:
        farbton = (farbton + 0.0015) % 1.0     # ein Durchlauf in ca. 1,5 Minuten
        anzeigen()
    if hinweis_bis and time.time() > hinweis_bis:
        flaeche.itemconfigure(hinweis, text="")
    # Bildschirmschoner fernhalten, solange die Lampe an ist
    if time.time() - letzter_reset > 60:
        subprocess.run(["xset", "s", "reset"], check=False)
        letzter_reset = time.time()
    fenster.after(100, takt)


def beenden():
    try:
        os.makedirs(os.path.dirname(SPEICHER), exist_ok=True)
        json.dump({"farbe": farbe, "stufe": stufe, "wechsel": wechsel},
                  open(SPEICHER, "w", encoding="utf-8"))
    except OSError:
        pass
    fenster.destroy()


fenster.bind("<Key>", taste)
fenster.bind("<Button-1>", lambda e: taste(type("E", (), {"keysym": "Right"})))
fenster.bind("<Button-3>", lambda e: beenden())
fenster.focus_force()
melden()
takt()
fenster.mainloop()
LAMPEEOF
chmod +x "$HEIM/.local/bin/lampe"

# Lichtwecker: Sonnenaufgang zum Wecken, Sonnenuntergang zum Einschlafen
cat > "$HEIM/.local/bin/sonne" <<'SONNEEOF'
#!/usr/bin/python3
# Lichtwecker für das Taschenmesser
#
#   sonne aufgang HH:MM MINUTEN [SENDERNAME SENDER-URL]
#       wartet unsichtbar bis (Weckzeit - Dauer), lässt dann den Bildschirm wie einen
#       Sonnenaufgang hell werden. Zur Weckzeit startet optional das Radio und wird
#       langsam lauter.  OK/Enter: Anzeige aus (Radio läuft weiter)
#                        Esc:      Anzeige und Radio aus
#
#   sonne untergang MINUTEN aus|an [SENDERNAME SENDER-URL]
#       Sonnenuntergang ab sofort; das Radio wird zum Ende hin leiser und hört auf.
#       "aus": Stick schaltet sich danach ab (der Fernseher geht dann meist in Standby)
#       "an":  danach bleibt der Bildschirm schwarz (z. B. weil ein Wecker gestellt ist)
#
# Zum Testen: Umgebungsvariable SONNE_TEMPO=60 lässt die Zeit 60-mal schneller laufen.
import json, math, os, socket, subprocess, sys, time

TEMPO = float(os.environ.get("SONNE_TEMPO", "1"))
_start_echt = time.time()
RADIO_SOCKET = "/tmp/radio-mpv.sock"
AUFGANG_AKTIV = "/tmp/sonnenaufgang-aktiv"

# Himmelsfarben vom Dunkel der Nacht bis zum hellen Morgen (Anteil 0..1 -> RGB)
VERLAUF = [
    (0.00, (0, 0, 0)),
    (0.12, (12, 2, 16)),
    (0.30, (70, 10, 22)),
    (0.48, (170, 45, 15)),
    (0.66, (245, 115, 30)),
    (0.82, (255, 180, 90)),
    (1.00, (255, 232, 195)),
]


def jetzt():
    return _start_echt + (time.time() - _start_echt) * TEMPO


def schlafe(sekunden):
    time.sleep(sekunden / TEMPO)


def farbe(anteil):
    anteil = min(max(anteil, 0.0), 1.0)
    for (a0, f0), (a1, f1) in zip(VERLAUF, VERLAUF[1:]):
        if anteil <= a1:
            t = (anteil - a0) / (a1 - a0)
            return tuple(round(c0 + (c1 - c0) * t) for c0, c1 in zip(f0, f1))
    return VERLAUF[-1][1]


def hexf(rgb):
    return "#%02x%02x%02x" % rgb


# ---------------------------------------------------------------- Radio
def radio_start(name, url, lautstaerke):
    subprocess.run(["pkill", "-f", "--", "--x11-name=radio"], check=False)
    try:
        with open("/tmp/radio-sender", "w", encoding="utf-8") as f:
            f.write(name)
    except OSError:
        pass
    try:
        subprocess.Popen(["mpv", "--x11-name=radio", "--no-video", "--force-window=no",
                          "--stop-screensaver=no", f"--volume={lautstaerke}",
                          f"--input-ipc-server={RADIO_SOCKET}", url],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def radio_lautstaerke(wert):
    try:
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(0.5)
            s.connect(RADIO_SOCKET)
            s.sendall(json.dumps({"command": ["set_property", "volume", round(wert)]}).encode() + b"\n")
    except OSError:
        pass


def radio_stopp():
    subprocess.run(["pkill", "-f", "--", "--x11-name=radio"], check=False)


# ---------------------------------------------------------------- Anzeige
class Himmel:
    """Vollbild mit Farbverlauf (unten heller als oben) und einer Sonne."""
    STREIFEN = 48

    def __init__(self, beenden):
        import tkinter as tk
        self.tk = tk
        self.fenster = tk.Tk()
        self.fenster.configure(background="black", cursor="none")
        self.B, self.H = self.fenster.winfo_screenwidth(), self.fenster.winfo_screenheight()
        self.fenster.geometry(f"{self.B}x{self.H}+0+0")
        self.fenster.attributes("-fullscreen", True)
        self.fenster.attributes("-topmost", True)
        self.bild = tk.Canvas(self.fenster, background="black", highlightthickness=0)
        self.bild.pack(fill="both", expand=True)
        h = self.H / self.STREIFEN
        self.streifen = [self.bild.create_rectangle(0, i * h, self.B, (i + 1) * h + 1, width=0, fill="black")
                         for i in range(self.STREIFEN)]
        r = self.H // 6
        self.sonne_r = r
        self.sonne = self.bild.create_oval(0, 0, 0, 0, width=0, fill="black")
        self.text = self.bild.create_text(self.B // 2, self.H // 6, fill="black",
                                          font=("DejaVu Sans", -(self.H // 9), "bold"), text="")
        self.unter = self.bild.create_text(self.B // 2, self.H // 6 + self.H // 9, fill="black",
                                           font=("DejaVu Sans", -(self.H // 26)), text="")
        self.letzter_reset = 0.0
        self.fenster.bind("<Key>", beenden)
        self.fenster.focus_force()

    def zeichnen(self, anteil, text="", unter=""):
        """anteil 0 = Nacht, 1 = voller Morgen."""
        for i, s in enumerate(self.streifen):
            tiefe = i / (self.STREIFEN - 1)              # 0 oben, 1 unten
            self.bild.itemconfigure(s, fill=hexf(farbe(anteil * (0.55 + 0.45 * tiefe))))
        # Sonne steigt ab ca. 35 % vom unteren Rand bis knapp über die Mitte
        s = min(max((anteil - 0.35) / 0.65, 0.0), 1.0)
        if s > 0:
            mx, r = self.B * 0.5, self.sonne_r
            my = self.H + r - s * (self.H * 0.45 + r)
            glanz = farbe(min(1.0, 0.75 + 0.25 * s))
            self.bild.coords(self.sonne, mx - r, my - r, mx + r, my + r)
            self.bild.itemconfigure(self.sonne, fill=hexf(tuple(min(255, c + 25) for c in glanz)))
        else:
            self.bild.coords(self.sonne, 0, 0, 0, 0)
        hell = sum(farbe(anteil * 0.6)) / 3
        schrift = "#3a2010" if hell > 140 else "#6a5040" if hell > 40 else "#2a2a2a"
        self.bild.itemconfigure(self.text, text=text, fill=schrift)
        self.bild.itemconfigure(self.unter, text=unter, fill=schrift)
        # Bildschirmschoner fernhalten
        if time.time() - self.letzter_reset > 60:
            subprocess.run(["xset", "s", "reset"], check=False)
            self.letzter_reset = time.time()

    def nach(self, ms, f):
        self.fenster.after(ms, f)

    def schliessen(self):
        self.fenster.destroy()

    def laufen(self):
        self.fenster.mainloop()


def uhrzeit(t):
    return time.strftime("%H:%M", time.localtime(t))


# ---------------------------------------------------------------- Aufgang
def aufgang(weckzeit, minuten, sender=None, url=None):
    hh, mm = (int(x) for x in weckzeit.split(":"))
    lt = time.localtime(jetzt())
    ziel = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, hh, mm, 0, 0, 0, -1))
    if ziel <= jetzt():
        ziel += 24 * 3600
    dauer = minuten * 60
    beginn = ziel - dauer

    while jetzt() < beginn:                       # unsichtbar warten
        schlafe(min(30, beginn - jetzt()))

    open(AUFGANG_AKTIV, "w").close()
    try:
        os.unlink("/tmp/lichtwecker.status")   # Wecker ist jetzt "ausgelöst"
    except OSError:
        pass
    zustand = {"radio": False, "radio_seit": 0.0}

    def taste(e):
        if e.keysym in ("Escape", "BackSpace", "q", "Q"):
            radio_stopp()
        ende()

    def ende():
        try:
            os.unlink(AUFGANG_AKTIV)
        except OSError:
            pass
        himmel.schliessen()

    himmel = Himmel(taste)

    def takt():
        t = jetzt()
        anteil = (t - beginn) / dauer
        if t < ziel:
            himmel.zeichnen(anteil, uhrzeit(t), f"Wecker {weckzeit}")
        else:
            himmel.zeichnen(1.0, uhrzeit(t), "Guten Morgen!")
            if url and not zustand["radio"]:
                radio_start(sender, url, 10)
                zustand["radio"], zustand["radio_seit"] = True, t
            if zustand["radio"]:
                # in 3 Minuten von 10 % auf 70 % lauter
                radio_lautstaerke(10 + min(1.0, (t - zustand["radio_seit"]) / 180) * 60)
            if t > ziel + 2 * 3600:               # nach 2 Stunden von selbst aus
                radio_stopp()
                ende()
                return
        himmel.nach(1000, takt)

    takt()
    himmel.laufen()


# ---------------------------------------------------------------- Untergang
def untergang(minuten, danach, sender=None, url=None):
    dauer = minuten * 60
    beginn = jetzt()
    ende_zeit = beginn + dauer
    zustand = {"fertig": False}

    def taste(e):
        radio_stopp()
        himmel.schliessen()

    himmel = Himmel(taste)
    if url:
        radio_start(sender, url, 50)

    def takt():
        t = jetzt()
        rest = 1 - (t - beginn) / dauer           # 1 -> 0
        if t < ende_zeit:
            himmel.zeichnen(0.88 * rest, "", "")
            if url and rest < 0.35:               # letztes Drittel: Radio leiser
                radio_lautstaerke(50 * rest / 0.35)
            himmel.nach(1000, takt)
            return
        if not zustand["fertig"]:
            zustand["fertig"] = True
            radio_stopp()
            himmel.zeichnen(0.0)
            if danach == "aus":
                subprocess.run(["systemctl", "poweroff"], check=False)
                return
        # schwarz bleiben, bis eine Taste gedrückt wird oder der Sonnenaufgang beginnt
        if os.path.exists(AUFGANG_AKTIV):
            himmel.schliessen()
            return
        himmel.zeichnen(0.0)
        himmel.nach(5000, takt)

    takt()
    himmel.laufen()


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) >= 3 and a[0] == "aufgang":
        aufgang(a[1], int(a[2]), *(a[3:5] if len(a) >= 5 else (None, None)))
    elif len(a) >= 3 and a[0] == "untergang":
        untergang(int(a[1]), a[2], *(a[3:5] if len(a) >= 5 else (None, None)))
    else:
        print(__doc__ or "Aufruf: sonne aufgang HH:MM MINUTEN [NAME URL] | sonne untergang MINUTEN aus|an [NAME URL]")
        sys.exit(1)
SONNEEOF
cat > "$HEIM/.local/bin/lichtwecker" <<'WECKEREOF'
#!/bin/bash
# Lichtwecker-Menü: Wecker mit Sonnenaufgang stellen/löschen, Einschlafen mit Sonnenuntergang.
# Die eigentliche Anzeige macht ~/.local/bin/sonne.
BREIT='window { width: 60%; }'
SONNE="$HOME/.local/bin/sonne"
STATUS=/tmp/lichtwecker.status                 # "HH:MM|Minuten|Sender", liegt im RAM
LETZTE="$HOME/.config/lichtwecker-letzte"       # zuletzt gestellte Weckzeit als Vorschlag
SENDER_LISTE="$HOME/.config/radiosender.txt"
NUR_LICHT="☀  Nur Licht, kein Radio"

wecker_aktiv() { pgrep -f "sonne aufgang" >/dev/null; }

meldung() {   # Hinweis anzeigen, verschwindet nach 6 Sekunden oder per Taste
  rofi -e "$1" -theme-str "$BREIT" &
  local p=$!
  ( sleep 6; kill "$p" 2>/dev/null ) &
  wait "$p" 2>/dev/null
}

waehle() {   # waehle "Frage" Eintrag …  -> gewählter Eintrag (leer bei Esc)
  printf '%s\n' "${@:2}" | rofi -dmenu -i -p "$1" -no-custom -theme-str "$BREIT"
}

dauer_waehlen() {
  local w
  w=$(waehle "Dauer" "15 Minuten" "30 Minuten" "45 Minuten" "60 Minuten")
  [ -n "$w" ] && echo "${w%% *}"
}

sender_waehlen() {   # -> "Name|URL", "-" für nur Licht, leer bei Abbruch
  local liste=("$NUR_LICHT") s w
  if [ -f "$SENDER_LISTE" ]; then
    while IFS= read -r s; do [ -n "$s" ] && liste+=("📻  ${s%%|*}"); done < "$SENDER_LISTE"
  fi
  w=$(waehle "Radio dazu?" "${liste[@]}")
  if [ -z "$w" ]; then return; fi
  if [ "$w" = "$NUR_LICHT" ]; then echo "-"; return; fi
  awk -F'|' -v n="${w#📻  }" '$1 == n { print; exit }' "$SENDER_LISTE"
}

starte_sonne() {     # starte_sonne ARGUMENTE … SENDER("Name|URL" oder "-")
  local sender=${*: -1}
  local args=("${@:1:$#-1}")
  if [ "$sender" != "-" ]; then args+=("${sender%%|*}" "${sender#*|}"); fi
  setsid "$SONNE" "${args[@]}" >/dev/null 2>&1 </dev/null &
}

MENUE=()
if wecker_aktiv && [ -f "$STATUS" ]; then
  IFS='|' read -r Z M S < "$STATUS"
  MENUE+=("⏰  Wecker steht auf $Z  ($M Min.${S:+, $S})" "✖  Wecker löschen")
fi
MENUE+=("⏰  Wecker stellen …" "🌇  Einschlafen …")

case "$(waehle "Lichtwecker" "${MENUE[@]}")" in
  "✖  Wecker löschen")
    pkill -f "sonne aufgang"; rm -f "$STATUS"
    meldung "Wecker gelöscht." ;;

  "⏰  Wecker stellen …")
    VOR=$(cat "$LETZTE" 2>/dev/null || echo "07:00")
    ZEIT=$(printf '' | rofi -dmenu -p "Weckzeit (z. B. 7:30)" -filter "$VOR" -l 0 -theme-str "$BREIT")
    [ -z "$ZEIT" ] && exit 0
    ZEIT=${ZEIT//./:}; ZEIT=${ZEIT// /}
    [[ $ZEIT =~ ^[0-9]{1,2}$ ]] && ZEIT="$ZEIT:00"
    if [[ $ZEIT =~ ^([0-9]{1,2}):([0-9]{2})$ ]] && (( 10#${BASH_REMATCH[1]} < 24 && 10#${BASH_REMATCH[2]} < 60 )); then
      ZEIT=$(printf '%02d:%02d' "$((10#${BASH_REMATCH[1]}))" "$((10#${BASH_REMATCH[2]}))")
    else
      meldung "$ZEIT ist keine gültige Uhrzeit. Beispiel: 7:30"; exit 1
    fi
    MIN=$(dauer_waehlen);      [ -z "$MIN" ] && exit 0
    SENDER=$(sender_waehlen);  [ -z "$SENDER" ] && exit 0
    pkill -f "sonne aufgang"
    starte_sonne aufgang "$ZEIT" "$MIN" "$SENDER"
    NAME=""; [ "$SENDER" != "-" ] && NAME=${SENDER%%|*}
    echo "$ZEIT|$MIN|$NAME" > "$STATUS"
    mkdir -p "$(dirname "$LETZTE")"; echo "$ZEIT" > "$LETZTE"
    meldung "Wecker gestellt: $ZEIT
Sonnenaufgang beginnt um $(date -d "$ZEIT $MIN minutes ago" +%H:%M).
Fernseher bitte anlassen!" ;;

  "🌇  Einschlafen …")
    MIN=$(dauer_waehlen);      [ -z "$MIN" ] && exit 0
    SENDER=$(sender_waehlen);  [ -z "$SENDER" ] && exit 0
    if wecker_aktiv; then
      DANACH=an                # Wecker gestellt: Stick muss anbleiben
    else
      case "$(waehle "Danach" "⏻  Stick ausschalten (Fernseher geht meist in Standby)" "▪  Bildschirm schwarz lassen")" in
        ⏻*) DANACH=aus ;;
        ▪*) DANACH=an ;;
        *)  exit 0 ;;
      esac
    fi
    starte_sonne untergang "$MIN" "$DANACH" "$SENDER" ;;
esac
WECKEREOF
chmod +x "$HEIM/.local/bin/sonne" "$HEIM/.local/bin/lichtwecker"

# Kamera: guvcview mit Rückmeldung (Blitz, "● Aufnahme") über dem Livebild
cat > "$HEIM/.local/bin/kamera" <<'KAMERAEOF'
#!/bin/bash
# Kamera: Livebild mit guvcview, Fotos/Videos auf die SD-Karte (sonst in den Home-Ordner).
# Im Livebild: I = Foto, V = Video starten/stoppen. Mit Ton, wenn ein Mikrofon da ist.
FOTOS="$HOME/SD/Fotos"; VIDEOS="$HOME/SD/Videos"
ls "$HOME/SD" >/dev/null 2>&1                           # SD-Karte einbinden lassen
if ! findmnt -n -t vfat,exfat,ext4 "$HOME/SD" >/dev/null 2>&1; then
  FOTOS="$HOME/Bilder"; VIDEOS="$HOME/Videos"
  rofi -e "Keine SD-Karte – Aufnahmen landen in Bilder/ und Videos/" &
  ( sleep 4; kill $! 2>/dev/null ) &
fi
mkdir -p "$FOTOS" "$VIDEOS"
# Ton nur aufnehmen, wenn ein Mikrofon da ist (z. B. in der Webcam)
TON=(-a none)
if wpctl inspect @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q 'media.class = "Audio/Source"'; then
  TON=(-a pulse -o mp3)
fi
"$HOME/.local/bin/kamera-anzeige" "$FOTOS" "$VIDEOS" &
ANZEIGE=$!
guvcview -x 640x480 "${TON[@]}" --image="$FOTOS/foto.jpg" --video="$VIDEOS/video.mkv"
kill "$ANZEIGE" 2>/dev/null
KAMERAEOF
cat > "$HEIM/.local/bin/kamera-anzeige" <<'ANZEIGEEOF'
#!/usr/bin/python3
# Rückmeldung zur Kamera: erscheint über dem Livebild von guvcview.
#   Foto gespeichert  -> kurzer weißer Blitz + "✔ Foto gespeichert"
#   Video wird größer -> "● Aufnahme mm:ss" (rot), danach "✔ Video gespeichert"
# Aufruf: kamera-anzeige FOTO-ORDNER VIDEO-ORDNER
import os, sys, time, tkinter as tk

FOTOS, VIDEOS = sys.argv[1], sys.argv[2]


def stand(ordner):
    try:
        return {e.name: e.stat().st_size for e in os.scandir(ordner) if e.is_file()}
    except OSError:
        return {}


fotos_bekannt = set(stand(FOTOS))
videos_vorher = stand(VIDEOS)
aufnahme_seit = None
zuletzt_gewachsen = 0.0
hinweis_bis = 0.0

fenster = tk.Tk()
fenster.withdraw()
H = fenster.winfo_screenheight()
B = fenster.winfo_screenwidth()

# kleines Schild oben links
schild = tk.Toplevel(fenster)
schild.overrideredirect(True)
schild.attributes("-topmost", True)
text = tk.Label(schild, font=("DejaVu Sans", -(H // 16), "bold"), fg="white", padx=H // 40, pady=H // 80)
text.pack()
schild.geometry(f"+{H // 30}+{H // 30}")
schild.withdraw()

# Blitz über den ganzen Bildschirm
blitz = tk.Toplevel(fenster)
blitz.overrideredirect(True)
blitz.attributes("-topmost", True)
blitz.configure(background="white")
blitz.geometry(f"{B}x{H}+0+0")
blitz.withdraw()


def zeigen(inhalt, farbe):
    text.configure(text=inhalt, bg=farbe)
    schild.configure(background=farbe)
    schild.deiconify()
    schild.lift()


def blitzen():
    blitz.deiconify()
    blitz.lift()
    fenster.after(150, blitz.withdraw)


def takt():
    global fotos_bekannt, videos_vorher, aufnahme_seit, zuletzt_gewachsen, hinweis_bis
    jetzt = time.time()

    # neue Fotos?
    fotos = set(stand(FOTOS))
    if fotos - fotos_bekannt:
        blitzen()
        if aufnahme_seit is None:
            zeigen("✔  Foto gespeichert", "#2e7d32")
            hinweis_bis = jetzt + 2
    fotos_bekannt = fotos

    # wächst ein Video?
    videos = stand(VIDEOS)
    gewachsen = any(videos.get(n, 0) > videos_vorher.get(n, -1) for n in videos)
    videos_vorher = videos
    if gewachsen:
        zuletzt_gewachsen = jetzt
        if aufnahme_seit is None:
            aufnahme_seit = jetzt
    if aufnahme_seit is not None:
        if jetzt - zuletzt_gewachsen > 3:            # seit 3 s nichts mehr geschrieben
            aufnahme_seit = None
            zeigen("✔  Video gespeichert", "#2e7d32")
            hinweis_bis = jetzt + 2.5
        else:
            d = int(jetzt - aufnahme_seit)
            zeigen(f"●  Aufnahme  {d // 60:02d}:{d % 60:02d}", "#c62828")

    if aufnahme_seit is None and hinweis_bis and jetzt > hinweis_bis:
        schild.withdraw()
        hinweis_bis = 0.0
    fenster.after(300, takt)


takt()
fenster.mainloop()
ANZEIGEEOF
chmod +x "$HEIM/.local/bin/kamera" "$HEIM/.local/bin/kamera-anzeige"

# ---------------------------------------------------------------------
# Auslastungsanzeige in der Leiste:  ⚙ CPU  ▦ RAM  ⇄ zram  ♨ Temperatur
# ---------------------------------------------------------------------
cat > "$HEIM/.local/bin/auslastung" <<'EOF'
#!/bin/bash
# Auslastung für die tint2-Leiste:  ⚙ CPU  ▦ RAM  ⇄ Auslagerung  ♨ Temperatur
read -r _ u n s i w x y z _ < /proc/stat; t1=$((u+n+s+i+w+x+y+z)); l1=$((i+w))
sleep 1
read -r _ u n s i w x y z _ < /proc/stat; t2=$((u+n+s+i+w+x+y+z)); l2=$((i+w))
cpu=$(( 100 * ((t2-t1) - (l2-l1)) / (t2-t1) ))
mem=$(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} /^SwapTotal/{st=$2} /^SwapFree/{sf=$2}
  END{printf "▦ %d%%", 100*(t-a)/t; s=(st-sf)/1024; if (s>=1) printf "  ⇄ %dM", s}' /proc/meminfo)
temp=""
for z in /sys/class/thermal/thermal_zone*/temp; do
  [ -r "$z" ] && { v=$(cat "$z"); [ "$v" -gt 0 ] 2>/dev/null && temp="  ♨ $((v/1000))°" && break; }
done
echo "⚙ ${cpu}%  ${mem}${temp}"
EOF
chmod +x "$HEIM/.local/bin/auslastung"

mkdir -p "$HEIM/.config/tint2"
[ -f "$HEIM/.config/tint2/tint2rc" ] || cp /etc/xdg/tint2/tint2rc "$HEIM/.config/tint2/"
if ! grep -q auslastung "$HEIM/.config/tint2/tint2rc"; then
  sed -i '/^panel_items/ s/C/EC/' "$HEIM/.config/tint2/tint2rc"
  cat >> "$HEIM/.config/tint2/tint2rc" <<'EOF'

# Auslastungsanzeige (Taschenmesser)
execp = new
execp_command = ~/.local/bin/auslastung
execp_interval = 3
execp_has_icon = 0
execp_continuous = 0
execp_font = DejaVu Sans 10
execp_font_color = #ffffff 100
execp_padding = 8 0
execp_centered = 1
EOF
fi

# kleine Hilfe im Home-Ordner
cat > "$HEIM/TASTEN.txt" <<'EOF'
F1 / Windows+Leertaste  Startmenü
Win+Tab                 reihum durch alle Programme
Win+R / S / L / W / K   Radio / YouTube-Suche / Lampe / Lichtwecker / Kamera
Alt+Tab                 zum zuletzt benutzten Programm
Alt+F4                  Programm schließen
Strg+Alt+T              Terminal
F11                     Vollbild
Windows+Pfeil hoch      Fenster maximieren
EOF

chown -R "$BENUTZER:$BENUTZER" "$HEIM"

# ---------------------------------------------------------------------
# WLAN vom Debian-Installer (/etc/network/interfaces) an den NetworkManager
# übergeben. Sonst zeigt das Netzwerk-Symbol ein rotes X und "WLAN einrichten"
# kann keine anderen Netze (z. B. Handy-Hotspot) wählen.
# Wirkt erst nach dem Neustart – eine laufende SSH-Sitzung bleibt bis dahin stehen.
# ---------------------------------------------------------------------
NETZ=/etc/network/interfaces
if [ -f "$NETZ" ] && grep -qE '^[[:space:]]*wpa-ssid' "$NETZ"; then
  echo ">> WLAN an NetworkManager übergeben"
  IFACE="$(awk '/^[[:space:]]*iface[[:space:]]/ {i=$2} /^[[:space:]]*wpa-ssid/ {print i; exit}' "$NETZ")"
  SSID="$(sed -n 's/^[[:space:]]*wpa-ssid[[:space:]]*//p' "$NETZ" | head -1)"
  PSK="$(sed -n 's/^[[:space:]]*wpa-psk[[:space:]]*//p' "$NETZ" | head -1)"
  systemctl start NetworkManager
  if nmcli -t -f NAME con show | grep -qxF "$SSID" \
     || nmcli con add type wifi ifname "$IFACE" con-name "$SSID" ssid "$SSID" \
          wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PSK" >/dev/null; then
    cp -n "$NETZ" "$NETZ.vor-taschenmesser"
    # alle Zeilen ab dem ersten Eintrag dieser Schnittstelle auskommentieren
    sed -i "/^[^#]*[[:space:]]$IFACE\([[:space:]]\|\$\)/,\$ s/^\([^#]\)/#\1/" "$NETZ"
    echo "   WLAN \"$SSID\" wird nach dem Neustart vom NetworkManager verwaltet."
  else
    echo "!! Übergabe fehlgeschlagen – WLAN bleibt wie bisher. Nach dem Neustart: F1 > WLAN einrichten." \
      | tee -a /root/taschenmesser-fehlend.txt
  fi
fi

# ---------------------------------------------------------------------
# Updates ohne Passwort: nur dieses eine, root-eigene Skript darf per sudo
# ohne Passwort laufen (Menü "System aktualisieren").
# ---------------------------------------------------------------------
cat > /usr/local/sbin/taschenmesser-update <<'UPDATEEOF'
#!/bin/sh
# Taschenmesser: System aktualisieren (darf ohne Passwort per sudo laufen)
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade
apt-get -y autoremove
apt-get clean
[ -x /usr/local/bin/yt-dlp ] && /usr/local/bin/yt-dlp -U
[ -x /usr/local/bin/deno ] && /usr/local/bin/deno upgrade
exit 0
UPDATEEOF
chown root:root /usr/local/sbin/taschenmesser-update
chmod 755 /usr/local/sbin/taschenmesser-update
echo "$BENUTZER ALL=(root) NOPASSWD: /usr/local/sbin/taschenmesser-update" > /etc/sudoers.d/taschenmesser-update
chmod 440 /etc/sudoers.d/taschenmesser-update
visudo -cf /etc/sudoers.d/taschenmesser-update >/dev/null || rm -f /etc/sudoers.d/taschenmesser-update

# ---------------------------------------------------------------------
# Aufräumen
# ---------------------------------------------------------------------
apt-get -y autoremove
apt-get clean

echo
echo "=============================================="
echo " Fertig! Jetzt neu starten:   sudo reboot"
echo " Danach per SSH über den Namen verbinden:"
echo "   ssh $BENUTZER@$(hostname)"
[ -f /root/taschenmesser-fehlend.txt ] && \
  echo " Hinweis: Einiges hat nicht geklappt, siehe /root/taschenmesser-fehlend.txt"
echo "=============================================="
