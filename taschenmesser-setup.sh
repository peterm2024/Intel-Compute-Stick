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

# WLAN auf dem Stick ist wackelig: Downloads mehrfach wiederholen
APT=(apt-get -o Acquire::Retries=5 -y --no-install-recommends)
apt-get -o Acquire::Retries=5 update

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
  zram-tools polkitd dbus-x11 python3 curl wget gpg unzip xdg-utils locales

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
  openssh-client keepassxc htop ncdu testdisk gddrescue

[ "$SSHSERVER" = "ja" ] && installiere openssh-server

if [ "$SIGNAL" = "ja" ]; then
  echo ">> Signal Desktop"
  wget -qO- https://updates.signal.org/desktop/apt/keys.asc | gpg --dearmor --yes \
    -o /usr/share/keyrings/signal-desktop-keyring.gpg
  echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/signal-desktop-keyring.gpg] https://updates.signal.org/desktop/apt xenial main' \
    > /etc/apt/sources.list.d/signal-xenial.list
  apt-get -o Acquire::Retries=5 update && installiere signal-desktop
fi

usermod -aG sudo,netdev,audio,video "$BENUTZER"

# ---------------------------------------------------------------------
# Sparsam mit RAM und eMMC
# ---------------------------------------------------------------------
# komprimierter Arbeitsspeicher-Auslagerungsbereich (wirkt wie ~1,5 GB RAM)
cat > /etc/default/zramswap <<'EOF'
ALGO=zstd
PERCENT=60
PRIORITY=100
EOF
systemctl enable --now zramswap 2>/dev/null
echo "vm.swappiness=100" > /etc/sysctl.d/90-zram.conf

# Systemprotokoll klein halten (schont den 8-GB-Speicher)
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/klein.conf <<'EOF'
[Journal]
SystemMaxUse=50M
EOF

systemctl enable NetworkManager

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
defaultPref("browser.cache.disk.capacity", 102400);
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
xset s off -dpms                # Fernseher nicht schwarz schalten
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
"""
s = s.replace("<keyboard>", "<keyboard>" + tasten, 1)
# neue Fenster automatisch maximieren (TV-Betrieb)
regel = """<application class="*"><maximized>yes</maximized><decor>yes</decor></application>"""
s = s.replace("<applications>", "<applications>\n  " + regel, 1)
open(p, "w", encoding="utf-8").write(s)
PYEOF

# ---------------------------------------------------------------------
# Das Startmenü (große Schrift, nur Tastatur nötig)
# ---------------------------------------------------------------------
mkdir -p "$HEIM/.local/bin" "$HEIM/.config/rofi"
cat > "$HEIM/.config/rofi/config.rasi" <<'EOF'
configuration { font: "DejaVu Sans 20"; show-icons: false; }
@theme "Arc-Dark"
window { width: 45%; }
listview { lines: 17; }
EOF

cat > "$HEIM/.local/bin/startmenue" <<'EOF'
#!/bin/bash
# Einträge: "Anzeigename|Befehl"
# LibreOffice läuft hell (GTK_THEME=Adwaita), alles andere im dunklen TV-Design.
EINTRAEGE=(
  "🌐  Internet (Firefox)|firefox-esr"
  "🤖  Claude (im Browser)|firefox-esr https://claude.ai"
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
  "🔊  Lautstärke|pavucontrol"
  "⬆  System aktualisieren|lxterminal -e bash -c 'sudo apt update && sudo apt full-upgrade -y; sudo apt clean; read -p \"Fertig – Enter drücken\"'"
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

# kleine Hilfe im Home-Ordner
cat > "$HEIM/TASTEN.txt" <<'EOF'
F1 / Windows+Leertaste  Startmenü
Alt+Tab                 zwischen Programmen wechseln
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
