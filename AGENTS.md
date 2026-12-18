# CLAUDE.md

Proiect: configurarea calculatoarelor slabe (2 GB RAM, HDD, 64 biți) din sala de
informatică a școlii: Linux Mint XFCE cu aspect de Windows 10, cont comun „elev" care se
resetează. Utilizatorul (profesor de informatică) scrie în română — răspunde în română.

- Decizii: programele de birou sunt ArtCraft (WordCraft/GridCraft/DeckCraft, `.deb` din
  `github.com/storytold/<app>/releases/latest`, verificat cu `SHA256SUMS.txt`) — **nu** LibreOffice; și PDFCraft.
  Executanți: Cangurul, Furnica (`EXECUTANTI`, `.deb` din `github.com/nazdravan/<app>`, aceeași funcție
  `instaleaza_din_github`). Programare: Thonny (apt) și VS Code (`.deb` oficial; postinst-ul lui adaugă depozitul Microsoft).
  Limba sistemului rămâne engleza (nu se instalează pachete de limbă română, nu se schimbă locale);
  se adaugă doar tastatura română, cu `us` implicit (`TASTATURI=us,ro`). LibreOffice se instalează
  doar de rezervă (`LIBREOFFICE=1`, fără pachete de limbă, nu pe Desktop). Resetarea refă doar
  `RESETARE="Desktop .local/share/Trash"` (Desktopul din șablon, Coșul golit); restul contului rămâne (`tot` = tot contul,
  `cont-elev reseteaza-tot`; scriptul de configurare folosește `reseteaza-tot`).
- `configurare-sala.sh` — un singur script bash, autonom (se copiază pe stick); toate
  fișierele de configurare sunt generate din el prin heredoc. Ținta: Linux Mint 22.x/23.x XFCE.
- `configurare-antix.sh` — aceeași idee pentru antiX 26.x full x64 (IceWM + zzzfm, slimski, fără
  systemd). Tema IceWM `Scoala-Win10` e generată de un bloc Python din script (XPM). Resetarea și
  zram/earlyoom sunt legate de `sessionstart_cmd`/`sessionstop_cmd` din `/etc/slimski.local.conf`,
  ca să meargă cu orice init (runit implicit, sysvinit, dinit, s6). KolourPaint nu se instalează
  pe antiX (KF6 → polkit → libsystemd0), de aceea Paint = Drawing.
- `configurare-q4os.sh` — Q4OS 6.x Trinity (TDE) x64, systemd. Aspectul NU se schimbă (decizie):
  profilul elevului = ce dă Q4OS unui cont nou (`q4os_home*.tar.gz` din `/usr/share/apps/q4os_system/share`,
  ca `populate_homedir.sh`) + tema `default_theme` din `/etc/q4os/q4base.conf` (`lsw_<temă>.tar.gz` din
  kthememanager/themes), deci identic cu adminul (meniul Bourbon, Waterleaf). Scriptul pune doar fundalul,
  iconițele de pe Desktop (cu `IconPositions`, grilă 92x114, câte `ICONITE_PE_COLOANA`), tastatura și setările
  programelor; cheile se schimbă cu `seteaza_ini`. Capcane: Q4OS pune `XDG_CONFIG_HOME=~/.configtde`;
  asistentul de prima logare se oprește cu `~/.local/share/q4os/.frstlogq4.stp` + `q4osrc first_login=false`,
  iar `.extrdq4.stp` oprește `populate_homedir.service` (ar suprascrie profilul);
  legăturile implicite de pe Desktop vin din `/opt/trinity/share/apps/kdesktop/Desktop` și se ascund cu
  copii `Hidden=true` în `~/.trinity/share/apps/kdesktop/Desktop`. Test: VM-ul `~/VMs/q4os-sala`
  (SSH root pe portul 2222). Butonul „Lock” din meniul Bourbon (`KQ4Menu`) nu se poate ascunde și ignoră
  `lock_screen`; elevul primește ACL `u:elev:---` pe `/opt/trinity/bin/kdesktop_lock` (refăcut de hook-ul
  apt `99sala-blocare-elev`), deci butonul nu face nimic. Resetarea: hook-uri în TDM `Xstartup`/`Xreset`.
- `instalare.sh` — instalare dintr-o comandă (`sudo bash -c "$(curl -fsSL …/instalare.sh)"`): recunoaște
  Mint/antiX/Q4OS după `/etc/linuxmint/info`, `/etc/antix-version`, `/etc/q4os_version` și rulează scriptul
  potrivit descărcat din `raw.githubusercontent.com/nazdravan/linux/main` (`SURSA=` îl schimbă, `VARIANTA=` forțează).
- `dezinstalare.sh` — anulează toate cele trei scripturi (șterge contul elev, restaurează `*.inainte-de-sala`,
  scoate tema/zram/BFQ/politica Firefox); păstrează programele și `/srv/lucrari`. Când un script nou scrie
  fișiere în sistem, adaugă-le și aici.
- Fundalul: `img/fundal.jpg` (1920×1080); funcția `ia_fundal` din fiecare script îl ia de lângă script
  (stick) sau din `$SURSA/img/fundal.jpg`; `FUNDAL_IMAGINE=` îl schimbă (cale/URL, `generat` = albastru,
  care e și rezerva dacă imaginea lipsește).
- `docs/index.html` — pagina de prezentare (GitHub Pages, sursa main /docs); pozele în `docs/img/` cu `credits.json`.
- `README.md` — instrucțiuni pentru profesor (instalare, `cont-elev`, clonare Clonezilla, antiX).

Testare: nu se poate rula pe macOS. Se testează în Docker cu imaginea `linuxmintd/mint22.3-amd64`
(`linuxmintd/mint23-amd64` e o imagine de dezvoltare stricată, repo „alfa"):

```bash
docker run -d --name sala22 -v "$PWD":/src:ro linuxmintd/mint22.3-amd64 sleep infinity
docker exec sala22 bash -c 'apt-get update && apt-get install -y xfce4-panel thunar lightdm locales sudo'
docker exec sala22 bash -c 'ACTUALIZARE=0 bash /src/configurare-sala.sh'
```

antiX: nu există imagine Docker. Rădăcina se scoate din ISO (`antiX/linuxfs`, squashfs) într-un
volum Docker `antixfs` (`bsdtar` + `unsquashfs` într-un container `debian:trixie`) și se testează cu
`chroot` din containerul `--privileged` (proc/dev/sys montate). Pentru capturi de ecran: Xvfb rulează
în containerul exterior, `/tmp/.X11-unix` e montat în chroot, IceWM/zzzfm pornesc ca `elev`, `scrot`.
(`docker import` al rădăcinii de 7 GB prin pipe e prea lent pe macOS.) ISO-urile utilizatorului:
`/Volumes/Ventoy/antiX-26.1_x64-full.iso`, `/Volumes/Ventoy/q4os-6.10-x64-tde.r2.iso` — nu descărca
alte ISO-uri. Q4OS: `live/filesystem.squashfs`; sesiunea TDE pornește în Xvfb cu
`su elev -c 'dbus-launch starttde'` (D-Bus de sistem pornit în chroot, șterge `/run/dbus/pid` vechi);
captura cu `xwd -root | convert`. Clicurile `xdotool` din containerul exterior NU ajung la kicker,
deci meniul Start nu se poate deschide în test.

Fără systemd/X în container: nu se verifică zram, earlyoom, LightDM și aspectul real al
panoului XFCE — acestea trebuie verificate pe un calculator real.

Capcană: scriptul rulează cu `set -o pipefail`; nu folosi `cmd | grep -q` (SIGPIPE face
condiția falsă) — folosește `grep ... >/dev/null` sau compară textul în bash.
