#!/usr/bin/env bash
# =============================================================================
#  configurare-q4os.sh — pregătește un calculator slab (2 GB RAM, HDD) din sala
#  de informatică pe Q4OS 6.x Trinity (64 biți): aspect apropiat de Windows 10,
#  optimizat pentru memorie puțină, cu tastatură română, cu un cont „elev" care
#  revine la starea inițială la fiecare intrare / ieșire / repornire.
#
#  Folosire (ca administrator, cu internet):
#      sudo bash configurare-q4os.sh
#
#  Scriptul poate fi rulat de mai multe ori. Setările se pot schimba mai jos
#  sau din linia de comandă:  sudo ELEV_PAROLA=1234 bash configurare-q4os.sh
# =============================================================================

# ---------------------------- SETĂRI -----------------------------------------
ELEV_USER="${ELEV_USER:-elev}"
ELEV_NUME="${ELEV_NUME:-Elev}"
ELEV_PAROLA="${ELEV_PAROLA:-elev}"
AUTOLOGIN="${AUTOLOGIN:-1}"                # 1 = la pornire intră direct în contul elev
RESETARE="${RESETARE:-Desktop .local/share/Trash}"   # se refac la resetare: Desktopul și Coșul ("tot" = tot contul)
TASTATURI="${TASTATURI:-us,ro}"
VARIANTE="${VARIANTE:-,std}"
COMUTARE_TASTATURA="${COMUTARE_TASTATURA:-grp:alt_shift_toggle}"
ARTCRAFT="${ARTCRAFT:-wordcraft gridcraft deckcraft pdfcraft}"   # programe ArtCraft (getartcraft.com/apps)
THONNY="${THONNY:-1}"                    # 1 = Thonny (Python pentru începători)
VSCODE="${VSCODE:-1}"                    # 1 = Visual Studio Code
CHROMIUM="${CHROMIUM:-1}"                # 1 = și Chromium (al doilea browser)
EXECUTANTI="${EXECUTANTI:-cangurul furnica}"   # executanți pentru algoritmi (github.com/nazdravan)
LIBREOFFICE="${LIBREOFFICE:-1}"          # 1 = și LibreOffice, de rezervă (în meniul cu toate programele)
BARA_PERSONALIZATA="${BARA_PERSONALIZATA:-0}"   # 1 = bara de jos ca în Windows 10 (implicit: bara Q4OS)
TEMA_WIN10="${TEMA_WIN10:-1}"              # 1 = descarcă tema GTK și iconițele Windows 10
ACTUALIZARE="${ACTUALIZARE:-1}"            # 1 = instalează și actualizările sistemului
FUNDAL_IMAGINE="${FUNDAL_IMAGINE:-}"    # imaginea de fundal (cale sau URL); gol = img/fundal.jpg din proiect, "generat" = albastru
SURSA="${SURSA:-https://raw.githubusercontent.com/nazdravan/linux/main}"   # de aici se descarcă img/fundal.jpg
# -----------------------------------------------------------------------------

set -Eeuo pipefail

DATE_DIR=/var/lib/cont-elev
SABLON="$DATE_DIR/sablon"
LOG=/var/log/configurare-sala.log
RESURSE=/usr/share/sala
FUNDAL="$RESURSE/fundal.jpg"
TDM_DIR=/etc/trinity/tdm
PASI_ESUATI=()

albastru=$'\033[1;34m'; verde=$'\033[1;32m'; galben=$'\033[1;33m'; rosu=$'\033[1;31m'; gri=$'\033[0m'
pas()    { printf '\n%s==> %s%s\n' "$albastru" "$*" "$gri"; }
ok()     { printf '%s    ✔ %s%s\n' "$verde" "$*" "$gri"; }
avert()  { printf '%s    ! %s%s\n' "$galben" "$*" "$gri"; }
eroare() { printf '%s    ✘ %s%s\n' "$rosu" "$*" "$gri" >&2; }
trap 'eroare "Eroare neașteptată la linia $LINENO (comanda: $BASH_COMMAND). Vezi $LOG"' ERR

# Copiază imaginea de fundal în $1: FUNDAL_IMAGINE (cale sau URL), altfel img/fundal.jpg
# de lângă script (pe stick), altfel $SURSA/img/fundal.jpg. Întoarce 1 dacă nu o are.
ia_fundal() {
    local tinta="$1" sursa="$FUNDAL_IMAGINE" langa tmp
    langa="$(dirname "$(readlink -f "$0")")/img/fundal.jpg"
    if [ -z "$sursa" ]; then
        if [ -f "$langa" ]; then sursa="$langa"; else sursa="$SURSA/img/fundal.jpg"; fi
    fi
    [ "$sursa" != generat ] || return 1
    tmp="$(mktemp)"
    case "$sursa" in
        http://*|https://*) wget -q -O "$tmp" "$sursa" || { rm -f "$tmp"; return 1; } ;;
        *) cp "$sursa" "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; } ;;
    esac
    case "$(head -c 4 "$tmp" | od -An -tx1 | tr -d ' \n')" in
        ffd8ff*|89504e47) install -D -m 644 "$tmp" "$tinta"; rm -f "$tmp"; ok "Fundal de ecran: $sursa" ;;
        *) rm -f "$tmp"; return 1 ;;
    esac
}

scrie() { install -d "$(dirname "$1")"; cat > "$1"; }
are_systemd() { [ -d /run/systemd/system ]; }
este_logat() { who | awk '{print $1}' | grep -x "$1" >/dev/null; }
optional() {
    local descriere="$1"; shift
    if "$@"; then ok "$descriere"; else avert "Nu a reușit: $descriere"; PASI_ESUATI+=("$descriere"); fi
}

# =============================================================================
verificari() {
    pas "Verificări"
    if [ "$(id -u)" -ne 0 ]; then
        eroare "Rulează scriptul ca administrator:  sudo bash $0"; exit 1
    fi
    if [ "$(uname -m)" != "x86_64" ]; then
        eroare "Scriptul e pentru Q4OS pe 64 de biți."; exit 1
    fi
    if [ -f /etc/q4os_version ]; then
        ok "Q4OS $(cat /etc/q4os_version)"
    else
        avert "Nu pare a fi Q4OS. Continui, dar unele lucruri pot să nu meargă."
    fi
    if [ -f /etc/q4oslivemedia ] && grep -qs ' / overlay' /proc/mounts; then
        eroare "Rulezi Q4OS de pe stick (live). Instalează-l mai întâi pe disc."; exit 1
    fi
    for f in /opt/trinity/bin/kicker "$TDM_DIR/tdmrc"; do
        [ -e "$f" ] || { eroare "Lipsește $f — ai nevoie de Q4OS cu desktopul Trinity (TDE)."; exit 1; }
    done
    if ! getent hosts deb.debian.org >/dev/null 2>&1; then
        avert "Nu pare să fie internet. Instalarea pachetelor poate eșua."
    fi
    ok "Jurnalul complet se scrie în $LOG"
}

# Pachete rămase instalate pe jumătate (de ex. un driver NVIDIA vechi care nu se compilează pentru
# nucleul nou) fac ca orice apt-get să eșueze. Încercăm să le terminăm; dacă nu se poate, explicăm.
verifica_dpkg() {
    dpkg --configure -a && return 0
    local stricate nv
    stricate="$(dpkg-query -W -f='${db:Status-Abbrev}|${Package}\n' 2>/dev/null \
                | awk -F'|' 'substr($1,2,1) ~ /[UFHWt]/ {print $2}' | sort -u | tr '\n' ' ')"
    eroare "Pachete instalate pe jumătate, care blochează apt: ${stricate:-necunoscute}"
    nv="$(grep -o 'nvidia-dkms-[0-9]*' <<<"$stricate" | head -n1 || true)"
    if [ -n "$nv" ]; then
        nv="${nv##*-}"
        eroare "Driverul NVIDIA $nv nu se poate compila pentru nucleul $(uname -r)."
        eroare "Alege alt driver din „Manager de drivere\" sau, din terminal, fie un driver mai nou:"
        eroare "    sudo apt-get install nvidia-driver-580"
        eroare "fie renunță la driverul NVIDIA (rămâne placa video integrată / nouveau):"
        eroare "    sudo apt-get purge 'nvidia.*-$nv\$' && sudo apt-get autoremove"
    else
        eroare "Repară-le întâi (sudo dpkg --configure -a; sudo apt-get -f install), apoi rulează din nou."
    fi
    eroare "Apoi pornește din nou acest script."
    exit 1
}

# =============================================================================
instaleaza_pachete() {
    pas "Instalez programele (poate dura 10-30 de minute pe HDD)"
    export DEBIAN_FRONTEND=noninteractive
    local apt_opt=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

    verifica_dpkg
    apt-get update
    if [ "$ACTUALIZARE" = "1" ]; then
        if apt-get "${apt_opt[@]}" dist-upgrade; then
            ok "Sistemul este actualizat"
        else
            verifica_dpkg
            avert "Actualizarea sistemului nu a reușit complet; continui cu instalarea programelor."
            PASI_ESUATI+=("actualizarea sistemului")
        fi
    fi

    apt-get "${apt_opt[@]}" install --no-install-recommends \
        rsync unzip wget python3 zram-tools earlyoom \
        firefox-esr dolphin-trinity kolourpaint-trinity kate-trinity vlc
    ok "Firefox, KolourPaint (în loc de Paint), KWrite (în loc de Notepad), VLC, zram, earlyoom"

}

# =============================================================================
# Programe care nu sunt în depozitele distribuției, publicate pe GitHub ca
# <nume>-<versiune>-linux-x86_64.deb + SHA256SUMS.txt:
#  - ArtCraft (https://getartcraft.com/apps): WordCraft, GridCraft, DeckCraft în loc de Word,
#    Excel, PowerPoint, plus PDFCraft pentru PDF-uri;
#  - executanții Cangurul și Furnica (github.com/nazdravan), pentru algoritmi.
# Luăm ultima versiune, o verificăm cu SHA256SUMS.txt și o instalăm cu apt (aduce și dependențele).
instaleaza_din_github() {
    local lista=() a
    for a in $ARTCRAFT; do lista+=("storytold/$a"); done
    for a in $EXECUTANTI; do lista+=("nazdravan/$a"); done
    pas "Programe de pe GitHub: ${ARTCRAFT} ${EXECUTANTI}"
    [ "${#lista[@]}" -gt 0 ] || return 0
    local apt_opt=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
    local tmp proiect app tag ver deb baza instalat debs=()
    tmp="$(mktemp -d)"; chmod 755 "$tmp"     # apt citește pachetele ca utilizatorul _apt
    for proiect in "${lista[@]}"; do
        app="${proiect#*/}"
        # …/releases/latest trimite la …/releases/tag/vX.Y.Z (fără API GitHub, fără limită)
        tag="$(wget -q -S --spider "https://github.com/$proiect/releases/latest" 2>&1 \
               | sed -n 's|.*[Ll]ocation: .*/releases/tag/\([^ ]*\).*|\1|p' | tail -n1 | tr -d '\r' || true)"
        if [ -z "$tag" ]; then
            avert "Nu găsesc ultima versiune $app (fără internet?)"; PASI_ESUATI+=("$app"); continue
        fi
        ver="${tag#v}"
        instalat="$(dpkg-query -W -f='${Version}' "$app" 2>/dev/null || true)"
        if [[ "$instalat" == "$ver" || "$instalat" == "$ver"-* ]]; then
            ok "$app $ver este deja instalat"; continue
        fi
        deb="$app-$ver-linux-x86_64.deb"
        baza="https://github.com/$proiect/releases/download/$tag"
        if wget -q -O "$tmp/$deb" "$baza/$deb" && wget -q -O "$tmp/SHA256SUMS-$app.txt" "$baza/SHA256SUMS.txt" \
           && (cd "$tmp" && grep "  $deb\$" "SHA256SUMS-$app.txt" | sha256sum -c --status -); then
            debs+=("$tmp/$deb")
        else
            avert "Nu am putut descărca sau verifica $deb"; PASI_ESUATI+=("$app")
        fi
    done
    if [ "${#debs[@]}" -gt 0 ]; then
        # Bibliotecile pe care programele le deschid la pornire (X11, Vulkan/OpenGL) și zenity,
        # pentru ferestrele Deschide/Salvează acolo unde nu există xdg-desktop-portal.
        local extra=() p
        for p in libx11-6 libx11-xcb1 libxkbcommon-x11-0 libxcursor1 libxi6 libxrandr2 \
                 libegl1 libgl1-mesa-dri mesa-vulkan-drivers zenity; do
            if [[ "$(LC_ALL=C apt-cache policy "$p" 2>/dev/null)" == *"Candidate: "[!\(]* ]]; then
                extra+=("$p")
            fi
        done
        if apt-get "${apt_opt[@]}" install --no-install-recommends "${debs[@]}" "${extra[@]}"; then
            ok "Instalat: $(printf '%s ' "${debs[@]##*/}")"
        else
            avert "Nu am putut instala programele de pe GitHub"; PASI_ESUATI+=("programele de pe GitHub")
        fi
    fi
    rm -rf "$tmp"
}

# =============================================================================
# LibreOffice, de rezervă pentru WordCraft/GridCraft/DeckCraft (fără pachetele de limbă).
instaleaza_libreoffice() {
    [ "$LIBREOFFICE" = "1" ] || return 0
    pas "LibreOffice (de rezervă)"
    local apt_opt=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
    if apt-get "${apt_opt[@]}" install --no-install-recommends \
            libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-gtk3; then
        ok "LibreOffice Writer, Calc, Impress"
    else
        avert "Nu am putut instala LibreOffice"; PASI_ESUATI+=("LibreOffice")
    fi
}

# =============================================================================
# Programare: Thonny (Python, din depozitele distribuției) și Visual Studio Code (pachetul
# oficial Microsoft; la instalare își adaugă singur depozitul packages.microsoft.com, deci
# se actualizează apoi prin apt, ca restul sistemului).
instaleaza_programare() {
    pas "Programare: Thonny, Visual Studio Code"
    local apt_opt=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
    if [ "$THONNY" = "1" ]; then
        if apt-get "${apt_opt[@]}" install --no-install-recommends thonny; then ok "Thonny"
        else avert "Nu am putut instala Thonny"; PASI_ESUATI+=("Thonny"); fi
    fi
    [ "$VSCODE" = "1" ] || return 0
    # .deb-urile noi de VS Code au lansatorul com.microsoft.VSCode.desktop (nu code.desktop)
    legatura_code() {
        [ -e /usr/share/applications/code.desktop ] || [ ! -e /usr/share/applications/com.microsoft.VSCode.desktop ] \
            || ln -s com.microsoft.VSCode.desktop /usr/share/applications/code.desktop
    }
    if dpkg-query -W -f='${Status}' code 2>/dev/null | grep 'ok installed' >/dev/null; then
        ok "Visual Studio Code este deja instalat (se actualizează prin apt)"; legatura_code; return 0
    fi
    local tmp; tmp="$(mktemp -d)"; chmod 755 "$tmp"
    # Fără comanda „copilot" pusă în PATH pentru elevi.
    echo "code code/add-copilot-command boolean false" | debconf-set-selections 2>/dev/null || true
    if wget -q -O "$tmp/code.deb" "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64" \
       && dpkg-deb -f "$tmp/code.deb" Package 2>/dev/null | grep -x code >/dev/null \
       && apt-get "${apt_opt[@]}" install --no-install-recommends "$tmp/code.deb"; then
        ok "Visual Studio Code $(dpkg-query -W -f='${Version}' code 2>/dev/null | cut -d- -f1)"
        legatura_code
    else
        avert "Nu am putut instala Visual Studio Code"; PASI_ESUATI+=("Visual Studio Code")
    fi
    rm -rf "$tmp"
}

# =============================================================================
# Chromium: al doilea browser (unele site-uri merg mai bine în el). Din depozitele
# distribuției (Linux Mint și Debian au pachet .deb, nu snap), fără pachetele de limbă.
# Politica: uBlock Origin Lite, fără procese în fundal după închidere, cache mic pe HDD.
instaleaza_chromium() {
    [ "$CHROMIUM" = "1" ] || return 0
    pas "Chromium"
    local apt_opt=(-y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
    if ! apt-get "${apt_opt[@]}" install --no-install-recommends chromium; then
        avert "Nu am putut instala Chromium"; PASI_ESUATI+=("Chromium"); return 0
    fi
    local d
    for d in /etc/chromium/policies/managed /etc/chromium-browser/policies/managed; do
        install -d "$d"
        cat > "$d/sala.json" <<'EOF'
{
  "ExtensionInstallForcelist": ["ddkjiahejlhfcafbddmgiahcphecmpfh;https://clients2.google.com/service/update2/crx"],
  "BackgroundModeEnabled": false,
  "MetricsReportingEnabled": false,
  "DefaultBrowserSettingEnabled": false,
  "PromotionalTabsEnabled": false,
  "PasswordManagerEnabled": false,
  "DiskCacheSize": 52428800,
  "HighEfficiencyModeEnabled": true
}
EOF
    done
    ok "Chromium $(dpkg-query -W -f='${Version}' chromium 2>/dev/null | cut -d- -f1) (uBlock Origin Lite, setări pentru memorie puțină)"
}

# =============================================================================
optimizeaza_memoria() {
    pas "Optimizez pentru 2 GB RAM și HDD"

    cat > /etc/default/zramswap <<'EOF'
# Configurat de configurare-q4os.sh
ALGO=zstd
PERCENT=100
PRIORITY=100
EOF
    cat > /etc/sysctl.d/90-sala-zram.conf <<'EOF'
# Configurat de configurare-q4os.sh: folosește zram mai devreme.
vm.swappiness=150
vm.page-cluster=0
EOF
    sysctl -q --system >/dev/null 2>&1 || true
    if are_systemd; then optional "zram pornit" systemctl enable --now zramswap.service; fi

    cat > /etc/default/earlyoom <<'EOF'
# Configurat de configurare-q4os.sh. Închide o filă de browser când se termină
# memoria; nu închide niciodată WordCraft, GridCraft, DeckCraft sau KolourPaint (lucrarea elevului).
EARLYOOM_ARGS="-r 0 -m 5 -s 10 --prefer '(^|/)(Web Content|Isolated Web Co|WebExtensions)$' --avoid '(^|/)(init|systemd|Xorg|tdm|twin|kicker|kdesktop|tdeinit|wordcraft|gridcraft|deckcraft|soffice.bin|thonny|code|cangurul|furnica|kolourpaint)$'"
EOF
    if are_systemd; then
        optional "earlyoom pornit" systemctl enable --now earlyoom.service
        systemctl restart earlyoom.service 2>/dev/null || true
    fi

    echo bfq > /etc/modules-load.d/sala-bfq.conf
    cat > /etc/udev/rules.d/60-sala-hdd-bfq.rules <<'EOF'
# Configurat de configurare-q4os.sh: BFQ pentru discurile rotative (HDD)
ACTION=="add|change", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
EOF
    modprobe bfq 2>/dev/null || true
    ok "BFQ pentru HDD"

    # GRUB: pornește direct, fără să aștepte la meniu.
    if [ -d /etc/default/grub.d ] || [ -f /etc/default/grub ]; then
        install -d /etc/default/grub.d
        cat > /etc/default/grub.d/90-sala.cfg <<'EOF'
# Configurat de configurare-q4os.sh: fără așteptare la meniul GRUB
GRUB_TIMEOUT=0
GRUB_TIMEOUT_STYLE=hidden
GRUB_RECORDFAIL_TIMEOUT=0
EOF
        if command -v update-grub >/dev/null 2>&1; then
            if update-grub >/dev/null 2>&1; then ok "GRUB: 0 secunde la pornire"; else avert "Nu a reușit: update-grub"; PASI_ESUATI+=("GRUB"); fi
        fi
    fi

    local politica d
    politica='{
  "policies": {
    "DisableTelemetry": true,
    "DisableFirefoxStudies": true,
    "DisablePocket": true,
    "DontCheckDefaultBrowser": true,
    "OverrideFirstRunPage": "",
    "OverridePostUpdatePage": "",
    "UserMessaging": { "WhatsNew": false, "ExtensionRecommendations": false,
                       "FeatureRecommendations": false, "SkipOnboarding": true, "MoreFromMozilla": false },
    "ExtensionSettings": {
      "uBlock0@raymondhill.net": {
        "installation_mode": "force_installed",
        "install_url": "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi"
      }
    },
    "Preferences": {
      "dom.ipc.processCount": { "Value": 2, "Status": "default" },
      "browser.tabs.unloadOnLowMemory": { "Value": true, "Status": "default" },
      "browser.sessionstore.interval": { "Value": 60000, "Status": "default" }
    }
  }
}'
    for d in /etc/firefox/policies /usr/lib/firefox-esr/distribution; do
        install -d "$d"; printf '%s\n' "$politica" > "$d/policies.json"
    done
    ok "Firefox: uBlock Origin și setări pentru memorie puțină"
}

# =============================================================================
seteaza_tastatura() {
    # Limba sistemului rămâne cea aleasă la instalare (engleza); adăugăm doar tastatura
    # română. Prima din listă (us) este cea implicită.
    pas "Tastatura: $TASTATURI"
    sed -i \
        -e "s/^XKBLAYOUT=.*/XKBLAYOUT=\"$TASTATURI\"/" \
        -e "s/^XKBVARIANT=.*/XKBVARIANT=\"$VARIANTE\"/" \
        -e "s/^XKBOPTIONS=.*/XKBOPTIONS=\"$COMUTARE_TASTATURA\"/" \
        /etc/default/keyboard
    ok "Tastatură: $TASTATURI (comutare cu Alt+Shift)"
}

# =============================================================================
descarca_tema() {   # $1 = URL arhivă, $2 = director destinație
    local url="$1" dest="$2" tmp src
    tmp="$(mktemp -d)"
    if ! wget -q -O "$tmp/arhiva.zip" "$url" || ! unzip -q "$tmp/arhiva.zip" -d "$tmp/x"; then
        rm -rf "$tmp"; return 1
    fi
    src="$(find "$tmp/x" -mindepth 1 -maxdepth 1 -type d | head -n1)"
    if [ -z "$src" ] || [ ! -f "$src/index.theme" ]; then rm -rf "$tmp"; return 1; fi
    rm -rf "$dest"; mv "$src" "$dest"; chmod -R a+rX "$dest"; rm -rf "$tmp"
}

instaleaza_teme() {
    pas "Aspectul Windows 10"
    TEMA_GTK="Adwaita"; TEMA_ICONITE="crystalsvg"
    if [ "$TEMA_WIN10" = "1" ]; then
        if descarca_tema https://github.com/B00merang-Project/Windows-10/archive/refs/heads/master.zip \
                         /usr/share/themes/Windows-10; then
            TEMA_GTK="Windows-10"; ok "Tema GTK Windows 10 (Firefox)"
        else
            avert "Nu am putut descărca tema GTK Windows 10"; PASI_ESUATI+=("tema GTK")
        fi
        if descarca_tema https://github.com/B00merang-Artwork/Windows-10/archive/refs/heads/master.zip \
                         /usr/share/icons/Windows-10; then
            # Iconițele care lipsesc (multe nume specifice Trinity) se iau din crystalsvg.
            sed -i '/^Inherits=/d' /usr/share/icons/Windows-10/index.theme
            sed -i '/^\[Icon Theme\]/a Inherits=crystalsvg,hicolor' /usr/share/icons/Windows-10/index.theme
            ln -sfn /usr/share/icons/Windows-10 /opt/trinity/share/icons/Windows-10
            TEMA_ICONITE="Windows-10"; ok "Iconițe Windows 10"
        else
            avert "Nu am putut descărca iconițele Windows 10"; PASI_ESUATI+=("iconițe")
        fi
    fi

    # Imagini generate aici: fundal albastru (de rezervă), fundalul închis al barei de jos
    # și butonul Start (grilă de 3x3 pătrățele albe).
    install -d "$RESURSE"
    python3 - "$RESURSE" <<'PY'
import struct, sys, zlib
D = sys.argv[1]
def png(path, w, h, pixel):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            raw += bytes(pixel(x, y))
    def bucata(tip, date):
        return struct.pack(">I", len(date)) + tip + date + struct.pack(">I", zlib.crc32(tip + date) & 0xFFFFFFFF)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bucata(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + bucata(b"IDAT", zlib.compress(bytes(raw), 9)) + bucata(b"IEND", b""))

sus, jos = (4, 20, 48), (0, 110, 200)
W, H = 1920, 1080
cache = {}
def fundal(x, y):
    t = max(0.0, min(1.0, 0.55 * ((x // 8 * 8) / (W - 1)) + 0.45 * (1 - y / (H - 1)))) ** 1.6
    k = round(t * 255)
    if k not in cache:
        cache[k] = tuple(int(sus[i] + (jos[i] - sus[i]) * k / 255) for i in range(3)) + (255,)
    return cache[k]
png(f"{D}/fundal.png", W, H, fundal)
png(f"{D}/bara.png", 64, 64, lambda x, y: (32, 32, 32, 255))
def start(x, y):
    for gx in range(3):
        for gy in range(3):
            bx, by = 4 + gx * 9, 4 + gy * 9
            if bx <= x < bx + 6 and by <= y < by + 6:
                return (255, 255, 255, 255)
    return (0, 0, 0, 0)
png(f"{D}/start.png", 32, 32, start)
PY
    chmod -R a+rX "$RESURSE"
    ok "Bara de jos, butonul Start"
    # Fundalul: img/fundal.jpg din proiect (vezi ia_fundal); altfel cel albastru generat mai sus.
    if ! ia_fundal "$FUNDAL"; then
        [ "$FUNDAL_IMAGINE" = generat ] || avert "Nu am găsit imaginea de fundal; rămâne fundalul albastru generat"
        FUNDAL="$RESURSE/fundal.png"
    fi
}

# =============================================================================
construieste_sablon() {
    pas "Construiesc profilul contului „$ELEV_USER\""
    local S="$DATE_DIR/sablon.nou" ACASA="/home/$ELEV_USER"
    rm -rf "$S"; install -d -m 700 "$DATE_DIR"; install -d "$S"
    cp -a /etc/skel/. "$S"/
    local C="$S/.trinity/share/config"
    # Chromium în meniul Start și pe Desktop doar dacă e instalat.
    local CHR_FAV="" CHR_DESK=""
    if [ -f /usr/share/applications/chromium.desktop ]; then
        CHR_FAV="chromium.desktop,"; CHR_DESK=/usr/share/applications/chromium.desktop
    fi

    # --- Fără asistentul Q4OS de la prima logare -----------------------------
    scrie "$S/.local/share/q4os/.frstlogq4.stp" <<'EOF'
[install]
desc=do_not_delete_this_file
timestamp=configurare-q4os
EOF
    printf '[General]\nfirst_login=false\n' | scrie "$C/q4osrc"
    printf '[General]\nFirstLogin=false\n' | scrie "$C/kpersonalizerrc"
    printf '[KSplash]\nTheme=None\n' | scrie "$C/ksplashrc"
    printf '[Main]\nAutostart=false\nDisabled=true\n' | scrie "$C/khotkeysrc"
    printf '[General]\nloginMode=default\nconfirmLogout=true\n' | scrie "$C/ksmserverrc"

    # --- Programe implicite: Dolphin (foldere) și Firefox (web) în loc de Konqueror ---
    scrie "$C/profilerc" <<'EOF'
[application/x-deb]
AllowAsDefault=true
Application=appsetup2.exu.desktop
GenericServiceType=Application
ServiceType=application/x-deb

[inode/directory - 1]
AllowAsDefault=true
Application=d3lphin.desktop
GenericServiceType=Application
Preference=1
ServiceType=inode/directory

[text/html - 1]
AllowAsDefault=true
Application=firefox-esr.desktop
GenericServiceType=Application
Preference=1
ServiceType=text/html

[application/xhtml+xml - 1]
AllowAsDefault=true
Application=firefox-esr.desktop
GenericServiceType=Application
Preference=1
ServiceType=application/xhtml+xml
EOF

    # --- Dolphin: panoul din stânga cu Home și toate folderele din Home; fără al doilea panou ---
    local ds="$S/.trinity/share/apps/d3lphin" f nume icon
    install -d "$ds"
    {
        printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE xbel>\n<xbel>\n'
        for f in ":Home:folder_home:" "Desktop:Desktop:desktop:/Desktop" "Documents:Documents:folder:/Documents" \
                 "Downloads:Downloads:folder:/Downloads" "Music:Music:folder:/Music" \
                 "Pictures:Pictures:folder:/Pictures" "Public:Public:folder:/Public" \
                 "Templates:Templates:folder:/Templates" "Videos:Videos:folder:/Videos"; do
            IFS=: read -r _ nume icon sub <<< "$f"
            printf ' <bookmark icon="%s" href="file://%s%s" >\n  <title>%s</title>\n  <info>\n   <metadata owner="http://www.kde.org" />\n  </info>\n </bookmark>\n' \
                "$icon" "$ACASA" "$sub" "$nume"
        done
        printf ' <bookmark icon="trashcan_full" href="trash:/" >\n  <title>Trash</title>\n  <info>\n   <metadata owner="http://www.kde.org" />\n  </info>\n </bookmark>\n</xbel>\n'
    } | scrie "$ds/bookmarks.xml"
    # Lansatorul Dolphin are "%u" între ghilimele: fără argument devine "" și Dolphin se deschide în /.
    # Copia din profil (fără ghilimele) îl face să pornească în Home.
    if [ -f /opt/trinity/share/applications/tde/d3lphin.desktop ]; then
        sed 's/"%u"/%u/' /opt/trinity/share/applications/tde/d3lphin.desktop \
            | scrie "$S/.trinity/share/applications/tde/d3lphin.desktop"
    fi
    scrie "$C/d3lphinrc" <<EOF
[General]
Home URL=file://$ACASA
Editable URL=false
Split View=false

[leftSidebar]
Selected Page=Bookmarks
Visible=true
Width=170

[rightSidebar]
Visible=false
EOF

    # --- Culori, fonturi, iconițe, limbă (ca în Windows 10) ------------------
    scrie "$C/kdeglobals" <<EOF
[General]
BrowserApplication=firefox-esr.desktop
background=240,240,240
foreground=0,0,0
windowBackground=255,255,255
windowForeground=0,0,0
buttonBackground=225,225,225
buttonForeground=0,0,0
selectBackground=0,120,215
selectForeground=255,255,255
linkColor=0,102,204
visitedLinkColor=102,0,153
alternateBackground=247,247,247
widgetStyle=q4os_tstyle02
font=DejaVu Sans,9,-1,5,50,0,0,0,0,0
menuFont=DejaVu Sans,9,-1,5,50,0,0,0,0,0
taskbarFont=DejaVu Sans,9,-1,5,50,0,0,0,0,0
toolBarFont=DejaVu Sans,9,-1,5,50,0,0,0,0,0
fixed=DejaVu Sans Mono,9,-1,5,50,0,0,0,0,0
XftAntialias=true
XftHintStyle=hintslight
XftSubPixel=rgb

[WM]
activeBackground=255,255,255
activeBlend=255,255,255
activeForeground=0,0,0
activeTitleBtnBg=255,255,255
inactiveBackground=255,255,255
inactiveBlend=255,255,255
inactiveForeground=153,153,153
inactiveTitleBtnBg=255,255,255
activeFont=DejaVu Sans,10,-1,5,50,0,0,0,0,0

[Icons]
Theme=$TEMA_ICONITE

[DesktopIcons]
Size=32

[Locale]
Language=en_US
Country=md

[KDE]
SingleClick=false
ShowIconsOnPushButtons=true

[Paths]
Trash[\$e]=\$HOME/Desktop/Trash/

[\$Version]
update_info=tdeaccel.upd:trinity.3/r1,mouse_cursor_theme.upd:trinity.4.99,socks.upd:trinity.0/r1,kded.upd:trinity.0,twin.upd:trinity.2Xinerama,klippershortcuts.upd:04112002

# Fără „Blochează sesiunea" (meniu, Ctrl+Alt+L) în contul elev.
[KDE Action Restrictions][\$i]
lock_screen=false
EOF

    # --- Ferestre: albe, butoanele _ □ ✕ în dreapta, un singur spațiu de lucru
    scrie "$C/twinrc" <<'EOF'
[Style]
PLUGIN=twin3_plastik
CustomButtonPositions=true
ButtonsOnLeft=M
ButtonsOnRight=IAX
ShowToolTips=true

[Desktops]
Number=1

[Windows]
FocusPolicy=ClickToFocus
EOF
    scrie "$C/twinplastikrc" <<'EOF'
[General]
TitleAlignment=AlignLeft
TitleShadow=false
AnimateButtons=false
ColoredBorder=false
MenuClose=false
EOF

    # --- Bara de jos: implicit rămâne cea din Q4OS (închisă la culoare, doar iconițe, ca în live).
    # BARA_PERSONALIZATA=1 pune bara de mai jos (Windows 10). Atenție: în ktaskbarrc valorile sunt
    # NUME (DisplayIconsOnly, GroupAlways), nu numere — numerele sunt ignorate de Q4OS 6.
    if [ "$BARA_PERSONALIZATA" = "1" ]; then
    scrie "$C/kickerrc" <<EOF
[\$Version]
update_info=kickerrc.upd:kde_3_1_sizeChanges,kickerrc.upd:kde_3_4_reverseLayout

[General]
Position=3
Size=4
CustomSize=40
Locked=true
Transparent=false
UseBackgroundTheme=true
BackgroundTheme=$RESURSE/bara.png
ColorizeBackground=false
ShowLeftHideButton=false
ShowRightHideButton=false
UseResizeHandle=false
LegacyKMenu=false
IExist=true
Applets2=KMenuButton_1,ServiceButton_1,ServiceButton_2,ServiceButton_3,ServiceButton_4,ServiceButton_5,ServiceButton_6,Applet_1,Applet_2,Applet_3,DesktopButton_1

[menus]
MenuEntryFormat=NameOnly
FirstRun=true
Favorites=ai.storyteller.wordcraft.desktop,ai.storyteller.gridcraft.desktop,ai.storyteller.deckcraft.desktop,tde-kolourpaint.desktop,tde-kwrite.desktop,cangurul.desktop,furnica.desktop,org.thonny.Thonny.desktop,code.desktop,firefox-esr.desktop,${CHR_FAV}tde-d3lphin.desktop

[KMenu]
CustomIcon=$RESURSE/start.png
ShowText=false
UseSearchBar=true

[buttons]
EnableIconZoom=false
EnableTileBackground=false

[KMenuButton_1]
FreeSpace2=0

[ServiceButton_1]
DesktopFile[\$e]=/opt/trinity/share/applications/tde/d3lphin.desktop
StorageId[\$e]=tde-d3lphin.desktop
FreeSpace2=0

[ServiceButton_2]
DesktopFile[\$e]=/usr/share/applications/firefox-esr.desktop
StorageId[\$e]=firefox-esr.desktop
FreeSpace2=0

[ServiceButton_3]
DesktopFile[\$e]=/usr/share/applications/ai.storyteller.wordcraft.desktop
StorageId[\$e]=ai.storyteller.wordcraft.desktop
FreeSpace2=0

[ServiceButton_4]
DesktopFile[\$e]=/usr/share/applications/ai.storyteller.gridcraft.desktop
StorageId[\$e]=ai.storyteller.gridcraft.desktop
FreeSpace2=0

[ServiceButton_5]
DesktopFile[\$e]=/usr/share/applications/ai.storyteller.deckcraft.desktop
StorageId[\$e]=ai.storyteller.deckcraft.desktop
FreeSpace2=0

[ServiceButton_6]
DesktopFile[\$e]=/opt/trinity/share/applications/tde/kolourpaint.desktop
StorageId[\$e]=tde-kolourpaint.desktop
FreeSpace2=0

[Applet_1]
ConfigFile[\$e]=taskbar_sala_rc
DesktopFile[\$e]=taskbarapplet.desktop
FreeSpace2=0.01

[Applet_2]
ConfigFile[\$e]=systemtray_panelappletrc
DesktopFile[\$e]=systemtrayapplet.desktop
FreeSpace2=1

[Applet_3]
ConfigFile[\$e]=clock_sala_rc
DesktopFile[\$e]=clockapplet.desktop
FreeSpace2=1

[DesktopButton_1]
FreeSpace2=1
EOF
    scrie "$C/ktaskbarrc" <<'EOF'
[$Version]
update_info=kickerrc.upd:kde_3_5_taskbarEnums

[General]
ShowAllWindows=true
ShowWindowListBtn=false
GroupTasks=GroupAlways
DisplayIconsNText=DisplayIconsOnly
IconSize=32
MinimumButtonHeight=41
SortByApp=true

[Appearance]
DrawButtons=false
ShowButtonOnHover=true
UseCustomColors=true
ActiveTaskTextColor=255,255,255
InactiveTaskTextColor=255,255,255
TaskBackgroundColor=60,60,60
EOF
    scrie "$C/taskbar_sala_rc" <<'EOF'
[General]
UseGlobalSettings=true
ShowAllWindows=true
ShowWindowListBtn=false
GroupTasks=GroupAlways
DisplayIconsNText=DisplayIconsOnly
IconSize=32
MinimumButtonHeight=41
SortByApp=true

[Appearance]
DrawButtons=false
ShowButtonOnHover=true
UseCustomColors=true
ActiveTaskTextColor=255,255,255
InactiveTaskTextColor=255,255,255
TaskBackgroundColor=60,60,60
EOF
    scrie "$C/clock_sala_rc" <<'EOF'
[General]
Type=Plain

[Plain]
Show_Date=true
Show_Seconds=false
Show_DayOfWeek=false
Foreground_Color=255,255,255
Background_Color=32,32,32
Font=DejaVu Sans,9,-1,5,50,0,0,0,0,0

[Date]
Foreground_Color=255,255,255
Background_Color=32,32,32
Font=DejaVu Sans,9,-1,5,50,0,0,0,0,0
EOF
    else
        # Bara Q4OS implicită (copiată de la un cont proaspăt): închisă la culoare, doar iconițe, ceas digital.
        # Fără ea, un cont creat din script primește bara goală din TDE (Q4OS o scrie doar la prima logare).
        scrie "$C/kickerrc" <<'EOF'
[$Version]
update_info=kickerrc.upd:kde_3_1_sizeChanges,kickerrc.upd:kde_3_4_reverseLayout

[Applet_1]
ConfigFile[$e]=taskbar_panelapplet_rc
DesktopFile[$e]=taskbarapplet.desktop
FreeSpace2=0

[Applet_3]
ConfigFile[$e]=systemtray_panelappletrc
DesktopFile[$e]=systemtrayapplet.desktop
FreeSpace2=1

[Applet_4]
ConfigFile[$e]=launcher_panelapplet_modernui_rc
DesktopFile[$e]=quicklauncher.desktop
FreeSpace2=0

[Applet_5]
ConfigFile[$e]=clock_panelapplet_rc
DesktopFile[$e]=clockapplet.desktop
FreeSpace2=1

[General]
Alignment=1
Applets2=KMenuButton_1,Applet_4,Applet_1,Applet_3,Applet_5
BackgroundTheme=/opt/trinity/share/apps/kicker/pics/panel-gradient1-q4.png
ColorizeBackground=true
CustomSize=42
ExpandSize=true
IExist=true
LegacyKMenu=false
Locked=true
OpenOnHover=true
Size=4
TintColor=43,49,53
TintColorFromStyle=43,49,53
TintValue=80
Transparent=true
UseBackgroundTheme=true
UseResizeHandle=false
panelIconWidth=48

[KMenu]
CustomIcon=kmenu
Text=
UseSearchBar=false
UseSidePixmap=false

[KMenuButton_1]
FreeSpace2=0

[buttons]
EnableIconZoom=true
EnableTileBackground=false

[menus]
Favorites=q4os-MyDocuments.desktop,q4os-controlpanel.desktop
MenuEntryFormat=NameAndDescription
EOF
        scrie "$C/ktaskbarrc" <<'EOF'
[$Version]
update_info=kickerrc.upd:kde_3_5_taskbarEnums

[Appearance]
ActiveTaskTextColor=255,255,255
HaloText=true
IconSize=32
InactiveTaskTextColor=195,195,195
Q4ButtonFrameType=1
TaskBackgroundColor=255,255,255
UseCustomColors=true

[General]
CycleWheel=false
DisplayIconsNText=DisplayIconsOnly
MinimumButtonHeight=38
MinimumButtonWidth=80
SortByApp=false
EOF
        printf '[General]\nUseGlobalSettings=true\n' | scrie "$C/taskbar_panelapplet_rc"
        scrie "$C/launcher_panelapplet_modernui_rc" <<'EOF'
[General]
Buttons=SPECIAL_BUTTON__SHOW_DESKTOP
ConserveSpace=true
DragEnabled=true
IconDim=48
EOF
        scrie "$C/clock_panelapplet_rc" <<'EOF'
[General]
Type=Plain

[Plain]
Background_Color=invalid
Font=Noto Sans UI,11,-1,5,75,0,0,0,0,0
Foreground_Color=220,220,220
Show_Date=false
Use_Shadow=true
EOF
    fi

    # --- Tastatura -----------------------------------------------------------
    local lista="" i=0 l v
    IFS=',' read -r -a _tl <<< "$TASTATURI"; IFS=',' read -r -a _tv <<< "$VARIANTE,"
    for l in "${_tl[@]}"; do
        v="${_tv[$i]:-}"; lista+="${lista:+,}$l${v:+($v)}"; i=$((i+1))
    done
    scrie "$C/kxkbrc" <<EOF
[Layout]
Use=true
LayoutList=$lista
Model=pc105
Options=$COMUTARE_TASTATURA
ResetOldOptions=true
EnableXkbOptions=true
ShowFlag=false
ShowSingle=false
EOF

    # --- Zona de notificare (tray): fără programe de prisos, ca la contul de administrator Q4OS.
    # Pornirea lor depinde de câte o cheie Autostart; rămân kxkb (tastatura) și kmix (volumul).
    printf '[General]\nAutoStart=false\n'  | scrie "$C/klipperrc"          # istoricul clipboardului
    printf '[General]\nAutostart=false\nEnabled=false\n' | scrie "$C/korgacrc"   # alarme calendar
    printf '[General]\nAutoStart=false\n'  | scrie "$C/ksensorsrc"         # senzori de temperatură
    printf '[General]\nAutostart=false\n'  | scrie "$C/tdehwdevicetrayrc"  # dispozitive hardware
    printf '[General]\nAutostart=false\n'  | scrie "$C/tderandrtrayrc"     # rezoluția ecranului

    # --- Desktop: fundal, fără ecran de blocare --------------------------------
    scrie "$C/kdesktoprc" <<EOF
[Desktop0]
BackgroundMode=Flat
Color1=0,60,120
Wallpaper=$FUNDAL
WallpaperMode=ScaleAndCrop
MultiWallpaperMode=NoMulti

[Background Common]
CommonDesktop=true

[General]
CopyDesktopLinks=false
SetVRoot=false

[Desktop Icons]
LockIcons=false
AlwaysFirstItems=Acest PC.desktop,Coș de gunoi.desktop

[Menubar]
ShowMenubar=false

[ScreenSaver]
Enabled=false
Lock=false
EOF

    # --- Dosare cu nume ca în Windows ----------------------------------------
    local cfg d
    for cfg in .config .configtde; do
        scrie "$S/$cfg/user-dirs.dirs" <<'EOF'
XDG_DESKTOP_DIR="$HOME/Desktop"
XDG_DOWNLOAD_DIR="$HOME/Downloads"
XDG_TEMPLATES_DIR="$HOME/Templates"
XDG_PUBLICSHARE_DIR="$HOME/Public"
XDG_DOCUMENTS_DIR="$HOME/Documents"
XDG_MUSIC_DIR="$HOME/Music"
XDG_PICTURES_DIR="$HOME/Pictures"
XDG_VIDEOS_DIR="$HOME/Videos"
EOF
        echo "en_US" > "$S/$cfg/user-dirs.locale"
        # Temă GTK pentru Firefox
        scrie "$S/$cfg/gtk-3.0/settings.ini" <<EOF
[Settings]
gtk-theme-name=$TEMA_GTK
gtk-icon-theme-name=$TEMA_ICONITE
gtk-font-name=DejaVu Sans 9
EOF
    done
    for d in Desktop Downloads Templates Public Documents Music Pictures Videos; do install -d "$S/$d"; done

    # --- Scurtături pe Desktop ----------------------------------------------
    scrie "$S/Desktop/Acest PC.desktop" <<'EOF'
[Desktop Entry]
Type=Link
Name=Acest PC
Icon=system
URL=media:/
EOF
    scrie "$S/Desktop/Coș de gunoi.desktop" <<'EOF'
[Desktop Entry]
Type=Link
Name=Coș de gunoi
Icon=trashcan_empty
EmptyIcon=trashcan_empty
URL=trash:/
EOF
    # Nume scurte în română în meniul Start (Kickoff afișează „GenericName").
    local app_id gen
    while IFS='|' read -r app_id gen; do
        for f in "/usr/share/applications/$app_id" "/opt/trinity/share/applications/tde/$app_id"; do
            [ -f "$f" ] || continue
            install -D -m 644 "$f" "$S/.local/share/applications/$app_id"
            sed -i -e '/^GenericName/d' -e "0,/^Name=.*/s//&\nGenericName=$gen/" "$S/.local/share/applications/$app_id"
            break
        done
    done <<'LISTA'
ai.storyteller.wordcraft.desktop|Documente
ai.storyteller.gridcraft.desktop|Tabele
ai.storyteller.deckcraft.desktop|Prezentări
kolourpaint.desktop|Desen
firefox-esr.desktop|Internet
LISTA

    # Fără iconița „Install Q4OS" (vine de pe stick-ul de instalare).
    for cfg in .config .configtde; do
        printf '[Desktop Entry]\nType=Application\nName=calamares\nHidden=true\n' \
            | scrie "$S/$cfg/autostart/calamares-desktop-icon.desktop"
    done

    # Iconițele fără poziție salvată sunt așezate de kdesktop înainte ca bara de jos să-și
    # rezerve locul, iar ultima ajunge sub marginea ecranului. „Sortează" (rearrangeIcons)
    # le pune în coloane după spațiul real. Rulează doar cât timp Desktopul vine din acest
    # șablon (semnul Desktop/.aranjeaza-iconitele, refăcut la fiecare resetare); un șablon
    # salvat cu „cont-elev salveaza" nu mai are semnul, deci așezarea profesorului rămâne.
    scrie /usr/local/bin/sala-aranjeaza-iconite <<'EOF'
#!/bin/sh
# Instalat de configurare-q4os.sh — așază iconițele de pe Desktop în coloane.
semn="$HOME/Desktop/.aranjeaza-iconitele"
[ -e "$semn" ] || exit 0
PATH="/opt/trinity/bin:$PATH"
i=0
until dcop kicker >/dev/null 2>&1 && dcop kdesktop KDesktopIface >/dev/null 2>&1; do
    i=$((i + 1)); [ "$i" -lt 60 ] || exit 0
    sleep 1
done
sleep 3   # bara își rezervă locul, iar kdesktop află noua zonă liberă
dcop kdesktop KDesktopIface rearrangeIcons >/dev/null 2>&1 && rm -f "$semn"
EOF
    chmod 755 /usr/local/bin/sala-aranjeaza-iconite
    : > "$S/Desktop/.aranjeaza-iconitele"
    for cfg in .config .configtde; do
        printf '[Desktop Entry]\nType=Application\nName=Aranjează iconițele\nExec=/usr/local/bin/sala-aranjeaza-iconite\nNoDisplay=true\nX-TDE-autostart-phase=2\n' \
            | scrie "$S/$cfg/autostart/sala-aranjeaza-iconite.desktop"
    done

    # Trinity afișează și legăturile sale implicite (My Computer, Web Browser...);
    # o copie personală cu Hidden=true le ascunde.
    for f in /opt/trinity/share/apps/kdesktop/Desktop/*; do
        [ -f "$f" ] || continue
        printf '[Desktop Entry]\nHidden=true\n' | scrie "$S/.trinity/share/apps/kdesktop/Desktop/$(basename "$f")"
    done
    local app f
    for app in /usr/share/applications/ai.storyteller.wordcraft.desktop /usr/share/applications/ai.storyteller.gridcraft.desktop \
               /usr/share/applications/ai.storyteller.deckcraft.desktop /opt/trinity/share/applications/tde/kolourpaint.desktop \
               /opt/trinity/share/applications/tde/kwrite.desktop \
               /usr/share/applications/cangurul.desktop /usr/share/applications/furnica.desktop \
               /usr/share/applications/org.thonny.Thonny.desktop /usr/share/applications/code.desktop \
               /usr/share/applications/firefox-esr.desktop $CHR_DESK; do
        if [ -e "$app" ]; then install -m 755 "$app" "$S/Desktop/$(basename "$app")"; else avert "Lipsește $app"; fi
    done

    # Pe Desktop programele se numesc ca analogul din Windows (Firefox, Paint, Notepad).
    # Se schimbă doar Name= din grupul [Desktop Entry] (și variantele traduse); acțiunile rămân neatinse.
    denumeste() {   # $1 = lansator de pe Desktop, $2 = nume afișat
        local d="$S/Desktop/$1"
        [ -f "$d" ] || return 0
        awk -v n="$2" '
            /^\[/ { if (g && !gata) { print "Name=" n; gata = 1 } g = ($0 == "[Desktop Entry]") }
            g && /^Name(\[[^]]*\])?=/ { next }
            { print }
            END { if (g && !gata) print "Name=" n }' "$d" > "$d.nou" && mv "$d.nou" "$d" && chmod 755 "$d"
    }
    denumeste firefox-esr.desktop Firefox
    denumeste kolourpaint.desktop Paint
    denumeste kwrite.desktop Notepad
    denumeste chromium.desktop Chromium

    # --- Visual Studio Code: fără telemetrie, fără pagina de bun-venit, fără keyring --------
    local vsc
    for vsc in .config .configtde; do
        scrie "$S/$vsc/Code/User/settings.json" <<'EOF'
{
    "telemetry.telemetryLevel": "off",
    "update.mode": "none",
    "workbench.startupEditor": "none",
    "workbench.tips.enabled": false,
    "extensions.ignoreRecommendations": true,
    "editor.fontSize": 16
}
EOF
    done
    # Fără întrebarea despre „keyring" (nu există pe toate desktopurile).
    printf '{\n    "password-store": "basic"\n}\n' | scrie "$S/.vscode/argv.json"

    # --- LibreOffice (de rezervă): interfață cu file și salvare în formatele Office -------
    # (Q4OS mută XDG_CONFIG_HOME în ~/.configtde, deci punem configurarea în ambele locuri.)
    local XCU="$S/.configtde/libreoffice/4/user/registrymodifications.xcu"
    scrie "$XCU" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<oor:items xmlns:oor="http://openoffice.org/2001/registry" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
<item oor:path="/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.text.TextDocument']"><prop oor:name="ooSetupFactoryDefaultFilter" oor:op="fuse"><value>MS Word 2007 XML</value></prop></item>
<item oor:path="/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.sheet.SpreadsheetDocument']"><prop oor:name="ooSetupFactoryDefaultFilter" oor:op="fuse"><value>Calc MS Excel 2007 XML</value></prop></item>
<item oor:path="/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.presentation.PresentationDocument']"><prop oor:name="ooSetupFactoryDefaultFilter" oor:op="fuse"><value>Impress MS PowerPoint 2007 XML</value></prop></item>
<item oor:path="/org.openoffice.Office.Common/Save/Document"><prop oor:name="WarnAlienFormat" oor:op="fuse"><value>false</value></prop></item>
<item oor:path="/org.openoffice.Office.Common/Misc"><prop oor:name="ShowTipOfTheDay" oor:op="fuse"><value>false</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Writer']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Calc']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.ToolbarMode/Applications/org.openoffice.Office.UI.ToolbarMode:Application['Impress']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.Notebookbar/Applications/org.openoffice.Office.UI.Notebookbar:Application['Writer']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.Notebookbar/Applications/org.openoffice.Office.UI.Notebookbar:Application['Calc']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
<item oor:path="/org.openoffice.Office.UI.Notebookbar/Applications/org.openoffice.Office.UI.Notebookbar:Application['Impress']"><prop oor:name="Active" oor:op="fuse"><value>notebookbar.ui</value></prop></item>
</oor:items>
EOF
    local lo_ver_scurt
    lo_ver_scurt="$(dpkg-query -W -f='${Version}' libreoffice-core 2>/dev/null | sed -E 's/^[0-9]+://; s/^([0-9]+\.[0-9]+).*/\1/')"
    if [ -n "$lo_ver_scurt" ]; then
        sed -i "s|</oor:items>|<item oor:path=\"/org.openoffice.Setup/Product\"><prop oor:name=\"ooSetupLastVersion\" oor:op=\"fuse\"><value>$lo_ver_scurt</value></prop></item>\n<item oor:path=\"/org.openoffice.Office.Common/Misc\"><prop oor:name=\"FirstRun\" oor:op=\"fuse\"><value>false</value></prop></item>\n</oor:items>|" "$XCU"
    fi
    install -D -m 644 "$XCU" "$S/.config/libreoffice/4/user/registrymodifications.xcu"

    if [ -d "$SABLON" ]; then
        rm -rf "$DATE_DIR/sablon.anterior"; mv "$SABLON" "$DATE_DIR/sablon.anterior"
        avert "Șablonul vechi e păstrat în $DATE_DIR/sablon.anterior"
    fi
    mv "$S" "$SABLON"
    ok "Profil Trinity: bară jos închisă, meniu Start, ferestre albe, $TEMA_ICONITE"
}

# =============================================================================
instaleaza_scripturi() {
    pas "Instalez comenzile de administrare"

    cat > /usr/local/sbin/cont-elev <<EOF
#!/bin/bash
# Instalat de configurare-q4os.sh — administrarea contului comun al elevilor.
ELEV="$ELEV_USER"
DATE_DIR="$DATE_DIR"
RESETARE="$RESETARE"   # dosarele care se refac la resetare ("tot" = tot contul)
EOF
    cat >> /usr/local/sbin/cont-elev <<'EOF'
set -euo pipefail
SABLON="$DATE_DIR/sablon"
PAUZA="$DATE_DIR/pauza"
ACASA="$(getent passwd "$ELEV" | cut -d: -f6)"
[ -n "$ACASA" ] && [ "$ACASA" != "/" ] || { echo "Nu găsesc contul $ELEV."; exit 1; }

este_logat() { who | awk '{print $1}' | grep -x "$ELEV" >/dev/null; }

# $1 = „tot": tot contul revine la șablon (setări, bară, Firefox…). Altfel se refac doar
# dosarele din RESETARE (ca în șablon); restul contului rămâne cum l-a lăsat elevul.
reseteaza() {
    [ -d "$SABLON" ] || { echo "Lipsește șablonul $SABLON"; exit 1; }
    pkill -KILL -u "$ELEV" 2>/dev/null || true
    sleep 1
    if [ "${1:-}" = "tot" ] || [ "$RESETARE" = "tot" ]; then
        rsync -a --delete "$SABLON"/ "$ACASA"/
    else
        local d lista="$RESETARE"
        # Pozițiile iconițelor de pe Desktop nu stau în dosarul Desktop, ci aici:
        case " $RESETARE " in *" Desktop "*) lista="$lista .trinity/share/apps/kdesktop/IconPositions" ;; esac
        for d in $lista; do
            case "$d" in ""|/*|*..*) continue ;; esac
            if [ -d "$SABLON/$d" ]; then
                install -d "$ACASA/$d"
                rsync -a --delete "$SABLON/$d"/ "$ACASA/$d"/
            elif [ -f "$SABLON/$d" ]; then
                rm -rf "${ACASA:?}/$d"; install -d "$ACASA/$(dirname "$d")"
                cp -a "$SABLON/$d" "$ACASA/$d"
            else
                rm -rf "${ACASA:?}/$d"
            fi
        done
    fi
    chown -R "$ELEV:$ELEV" "$ACASA"
    chmod 750 "$ACASA"
}

ajutor() {
    cat <<TXT
Administrarea contului „$ELEV" (rulează cu sudo):

  sudo cont-elev stare        arată dacă resetarea automată e pornită
  sudo cont-elev pauza        oprește resetarea (ca să poți schimba ceva în contul elevului)
  sudo cont-elev salveaza     salvează contul elevului, așa cum e acum, ca nou șablon
                              (și repornește resetarea automată)
  sudo cont-elev porneste     repornește resetarea automată, fără a salva
  sudo cont-elev reseteaza    resetează chiar acum dosarele: $RESETARE
  sudo cont-elev reseteaza-tot  tot contul revine la șablon (și setările, bara, Firefox)
  sudo cont-elev anuleaza     revine la șablonul de dinainte de ultima salvare

Cum schimbi ce văd elevii (iconițe, fundal, programe pe Desktop):
  1. sudo cont-elev pauza
  2. ieși din sesiune, intră ca „$ELEV", fă modificările, ieși din sesiune
  3. intră din nou ca profesor:  sudo cont-elev salveaza
TXT
}

case "${1:-ajutor}" in
    stare|ajutor) ;;
    *) [ "$(id -u)" -eq 0 ] || { echo "Rulează cu sudo:  sudo cont-elev ${1:-}"; exit 1; } ;;
esac

case "${1:-ajutor}" in
    auto)   # chemat la pornire și de TDM la intrarea / ieșirea elevului
        if [ -e "$DATE_DIR/profil-nou" ]; then   # scriptul de configurare a rulat cu elevul logat
            reseteaza tot; rm -f "$DATE_DIR/profil-nou"; exit 0
        fi
        [ -e "$PAUZA" ] && exit 0
        reseteaza ;;
    reseteaza|reset)
        if este_logat; then echo "Elevul este încă logat. Mai întâi ieși din sesiunea lui."; exit 1; fi
        reseteaza; echo "Contul $ELEV a fost resetat ($RESETARE)." ;;
    reseteaza-tot)
        if este_logat; then echo "Elevul este încă logat. Mai întâi ieși din sesiunea lui."; exit 1; fi
        reseteaza tot; rm -f "$DATE_DIR/profil-nou"; echo "Tot contul $ELEV a revenit la șablon." ;;
    pauza)
        touch "$PAUZA"
        echo "Resetarea automată este OPRITĂ. Modificările din contul $ELEV se păstrează."
        echo "Când termini: sudo cont-elev salveaza" ;;
    porneste)
        rm -f "$PAUZA"; echo "Resetarea automată este PORNITĂ." ;;
    salveaza)
        if este_logat; then echo "Elevul este încă logat. Ieși din sesiunea lui, apoi rulează din nou."; exit 1; fi
        pkill -KILL -u "$ELEV" 2>/dev/null || true
        rm -rf "$DATE_DIR/sablon.nou"
        rsync -a --delete \
            --exclude='.cache/' --exclude='.local/share/Trash/' --exclude='Desktop/Trash/' \
            --exclude='.xsession-errors*' --exclude='.local/share/recently-used.xbel' \
            --exclude='.DCOPserver_*' --exclude='.ICEauthority' --exclude='.mcop/' \
            --exclude='.mozilla/firefox-esr/*/cache2/' --exclude='.mozilla/firefox/*/cache2/' \
            "$ACASA"/ "$DATE_DIR/sablon.nou"/
        rm -rf "$DATE_DIR/sablon.anterior"
        [ -d "$SABLON" ] && mv "$SABLON" "$DATE_DIR/sablon.anterior"
        mv "$DATE_DIR/sablon.nou" "$SABLON"
        rm -f "$PAUZA"
        echo "Șablon salvat. Resetarea automată este PORNITĂ."
        echo "(Dacă ceva nu e bine: sudo cont-elev anuleaza)" ;;
    anuleaza)
        [ -d "$DATE_DIR/sablon.anterior" ] || { echo "Nu există un șablon anterior."; exit 1; }
        rm -rf "$DATE_DIR/sablon.nou"
        mv "$SABLON" "$DATE_DIR/sablon.nou"
        mv "$DATE_DIR/sablon.anterior" "$SABLON"
        mv "$DATE_DIR/sablon.nou" "$DATE_DIR/sablon.anterior"
        echo "Am revenit la șablonul anterior. Ca să-l aplici acum: sudo cont-elev reseteaza-tot" ;;
    stare)
        if [ -e "$PAUZA" ]; then echo "Resetare automată: OPRITĂ (pauză)"; else echo "Resetare automată: PORNITĂ"; fi
        if este_logat; then echo "Elevul este logat acum."; fi ;;
    *) ajutor ;;
esac
EOF
    chmod 755 /usr/local/sbin/cont-elev

    # TDM rulează Xstartup (înainte de sesiune) și Xreset (după), ca root, cu $USER setat.
    local f
    for f in Xstartup Xreset; do
        [ -f "$TDM_DIR/$f" ] || continue
        [ -f "$TDM_DIR/$f.inainte-de-sala" ] || cp -a "$TDM_DIR/$f" "$TDM_DIR/$f.inainte-de-sala"
        sed -i '/# >>> sala/,/# <<< sala/d' "$TDM_DIR/$f"
        sed -i "1a # >>> sala: resetarea contului elevului (configurare-q4os.sh)\n[ \"\$USER\" = \"$ELEV_USER\" ] \&\& /usr/local/sbin/cont-elev auto >/dev/null 2>\&1\n# <<< sala" "$TDM_DIR/$f"
    done

    cat > /etc/systemd/system/cont-elev-reset.service <<'EOF'
[Unit]
Description=Resetează contul elevului la starea din șablon
After=local-fs.target
Before=display-manager.service tdm.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/cont-elev auto

[Install]
WantedBy=multi-user.target
EOF
    if are_systemd; then
        systemctl daemon-reload
        optional "Resetare la pornire activată" systemctl enable cont-elev-reset.service
    else
        ln -sf /etc/systemd/system/cont-elev-reset.service \
            /etc/systemd/system/multi-user.target.wants/cont-elev-reset.service 2>/dev/null || true
    fi
    ok "Comanda pentru profesor: sudo cont-elev"
}

# =============================================================================
seteaza_tdmrc() {   # $1 = secțiune, $2 = cheie, $3 = valoare
    python3 - "$TDM_DIR/tdmrc" "$1" "$2" "$3" <<'PY'
import sys, re
path, sect, key, val = sys.argv[1:]
lines = open(path).read().split("\n")
start = next((i for i, l in enumerate(lines) if l.strip() == f"[{sect}]"), None)
if start is None:
    lines += ["", f"[{sect}]", f"{key}={val}"]
else:
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines))
    for i in range(start + 1, end):
        if re.match(rf"#?\s*{re.escape(key)}\s*=", lines[i]):
            lines[i] = f"{key}={val}"
            break
    else:
        lines.insert(start + 1, f"{key}={val}")
open(path, "w").write("\n".join(lines))
PY
}

creeaza_cont_elev() {
    pas "Contul „$ELEV_USER\""
    if ! id "$ELEV_USER" >/dev/null 2>&1; then
        useradd -m -s /bin/bash -c "$ELEV_NUME" "$ELEV_USER"
        ok "Cont creat"
    else
        ok "Contul există deja"
    fi
    echo "$ELEV_USER:$ELEV_PAROLA" | chpasswd
    local g
    for g in audio video plugdev cdrom netdev scanner lp bluetooth; do
        getent group "$g" >/dev/null && gpasswd -a "$ELEV_USER" "$g" >/dev/null
    done
    for g in sudo adm lpadmin sambashare; do
        if id -nG "$ELEV_USER" | tr ' ' '\n' | grep -x "$g" >/dev/null; then gpasswd -d "$ELEV_USER" "$g" >/dev/null; fi
    done
    ok "Fără drepturi de administrator, parola: $ELEV_PAROLA"

    [ -f "$TDM_DIR/tdmrc.inainte-de-sala" ] || cp -a "$TDM_DIR/tdmrc" "$TDM_DIR/tdmrc.inainte-de-sala"
    if [ "$AUTOLOGIN" = "1" ]; then
        seteaza_tdmrc "X-:0-Core" AutoLoginEnable true
        seteaza_tdmrc "X-:0-Core" AutoLoginUser "$ELEV_USER"
        seteaza_tdmrc "X-:0-Core" AutoLoginAgain false
        ok "La pornire intră automat în contul elev"
    else
        seteaza_tdmrc "X-:0-Core" AutoLoginEnable false
    fi
    ok "Ecranul de logare (TDM) resetează contul la intrare și la ieșire"

    if este_logat "$ELEV_USER"; then
        touch "$DATE_DIR/profil-nou"   # cont-elev auto aplică tot șablonul la următoarea resetare
        avert "Elevul este logat acum; profilul nou se aplică la următoarea logare"
    else
        /usr/local/sbin/cont-elev reseteaza-tot >/dev/null
        ok "Contul elev are profilul nou"
    fi
}

# =============================================================================
rezumat() {
    pas "Gata!"
    if [ "${#PASI_ESUATI[@]}" -gt 0 ]; then
        avert "Pași care nu au reușit (restul e configurat): ${PASI_ESUATI[*]}"
    fi
    cat <<EOF

  Repornește calculatorul:  sudo reboot

  • Contul elevilor: „$ELEV_USER" (parola „$ELEV_PAROLA")$( [ "$AUTOLOGIN" = 1 ] && echo ", intră automat la pornire")
  • La ieșire și la repornire se refac: $( [ "$RESETARE" = tot ] && echo "tot contul" || echo "$RESETARE" | sed "s/\.local\/share\/Trash/Coșul de gunoi/" )
  • Profesorul: ieși din sesiune și alege contul tău în ecranul de logare.
  • Ajutor pentru contul elev:  sudo cont-elev ajutor
  • Setările vechi ale ecranului de logare: $TDM_DIR/*.inainte-de-sala

EOF
}

main() {
    touch "$LOG"; chmod 600 "$LOG"
    exec > >(tee -a "$LOG") 2>&1
    echo "===== configurare-q4os.sh — $(date '+%Y-%m-%d %H:%M') ====="
    verificari
    instaleaza_pachete
    instaleaza_din_github
    instaleaza_libreoffice
    instaleaza_programare
    instaleaza_chromium
    optimizeaza_memoria
    seteaza_tastatura
    instaleaza_teme
    instaleaza_scripturi
    construieste_sablon
    creeaza_cont_elev
    rezumat
}

main "$@"
