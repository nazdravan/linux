# Linux pentru sala de informatică

Scripturi care transformă un calculator slab (2 GB RAM, HDD, 64 de biți) într-un
calculator de clasă: **Linux cu aspect de Windows 10**, optimizat pentru memorie
puțină, cu tastatură română, cu un cont comun **„elev"** în care Desktopul și Coșul de gunoi
se golesc singure după fiecare oră.

Sunt trei variante, câte una pentru fiecare sistem:

| Script | Sistem | Când |
|---|---|---|
| `configurare-sala.sh` | Linux Mint XFCE 22/23 | implicit: arată cel mai aproape de Windows 10, ușor de întreținut |
| `configurare-antix.sh` | antiX 26.x full, 64 biți | dacă Mint e prea lent: consumă ~400 MB RAM mai puțin |
| `configurare-q4os.sh` | Q4OS 6.x Trinity, 64 biți | intermediar: mai ușor decât Mint, mai aproape de Windows decât antiX |

Mai jos e descrisă varianta Mint; diferențele sunt la [Varianta antiX](#varianta-antix)
și [Varianta Q4OS](#varianta-q4os).

## Ce face scriptul

| | |
|---|---|
| **Aspect Windows 10** | bara și meniul Start rămân cele implicite din Mint; temă și iconițe Windows 10, fundalul din `img/fundal.jpg`, un singur spațiu de lucru |
| **Programe** | [ArtCraft](https://getartcraft.com/apps) WordCraft / GridCraft / DeckCraft (în loc de Word / Excel / PowerPoint), PDFCraft (PDF), LibreOffice de rezervă, KolourPaint (în loc de Paint), un editor de text simplu (în loc de Notepad), Firefox și Chromium, VLC (filme, muzică); pentru algoritmi și programare **Cangurul**, **Furnica**, **Thonny** (Python) și **Visual Studio Code** |
| **Ca în Office** | WordCraft, GridCraft și DeckCraft au panglică ca Office și lucrează direct cu **.docx, .xlsx, .pptx**; se descarcă de pe GitHub (ultima versiune, verificată cu SHA256) |
| **2 GB RAM + HDD** | zram (memorie comprimată), earlyoom (închide o filă de browser în loc să blocheze calculatorul; nu închide niciodată programele de birou), BFQ pentru HDD, fără efecte grafice, Firefox cu uBlock Origin și mai puține procese |
| **Limbă și tastatură** | sistemul rămâne în limba aleasă la instalare (engleză); se adaugă tastatura Română (standard) lângă US, care rămâne implicită; comutare cu **Alt+Shift** |
| **Contul „elev"** | fără drepturi de administrator, ecranul nu se blochează niciodată (nici singur, nici cu Super+L sau din meniu), fără ferestre de bun-venit și actualizări; intră automat la pornire |
| **Resetare** | la ieșirea din sesiune și la repornire, **Desktopul** revine la șablon (fișierele elevilor de pe el se șterg, scurtăturile revin) și se golește **Coșul de gunoi**. Restul contului (Documents, Downloads, Pictures, setările, Firefox…) rămâne neatins. |

## Instalare dintr-o comandă

Pe un calculator cu Linux Mint XFCE, Q4OS sau antiX deja instalat, deschide Terminalul
în contul profesorului și scrie:

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/nazdravan/linux/main/instalare.sh)"
```

`instalare.sh` recunoaște sistemul și rulează scriptul potrivit. Fără `curl`:
`sudo bash -c "$(wget -qO- https://raw.githubusercontent.com/nazdravan/linux/main/instalare.sh)"`.
Setările (vezi tabelul de mai jos) se pun după `sudo`, de exemplu
`sudo AUTOLOGIN=0 bash -c "$(curl -fsSL …/instalare.sh)"`.

Dezinstalare (întreabă înainte; programele rămân):

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/nazdravan/linux/main/dezinstalare.sh)"
```

Cu `PASTREAZA_ELEV=1` contul elev rămâne, cu `STERGE_LUCRARI=1` se șterge și
`/srv/lucrari` (dosarul de lucrări din versiunile vechi), cu `DA=1` nu mai întreabă.

## Pași

### 1. Instalează Linux Mint XFCE

1. Descarcă **Linux Mint XFCE** (64 de biți) de pe <https://linuxmint.com/download.php>.
2. Scrie-l pe un stick cu [Rufus](https://rufus.ie) sau [balenaEtcher](https://etcher.balena.io).
3. Instalează pe primul calculator. La instalare:
   - limba: **English** (scriptul nu instalează limba română, doar tastatura);
   - creează contul **profesorului** (cu parolă pe care elevii nu o știu) — acesta e
     contul de administrator;
   - bifează instalarea codecurilor multimedia.

### 2. Rulează scriptul

Copiază `configurare-sala.sh` pe calculator (de pe stick sau descarcă-l; pune lângă el și dosarul
`img/` cu `fundal.jpg`, altfel fundalul se descarcă de pe GitHub), deschide **Terminalul** în
dosarul cu scriptul și scrie:

```bash
sudo bash configurare-sala.sh
```

Durează 10–30 de minute (HDD-ul e lent). La final: `sudo reboot`.

Setările se pot schimba la începutul scriptului sau la rulare, de exemplu:

```bash
sudo ELEV_PAROLA=1234 AUTOLOGIN=0 TASTATURI=us,ro,ru VARIANTE=,std, bash configurare-sala.sh
```

| Setare | Implicit | Ce înseamnă |
|---|---|---|
| `ELEV_USER` / `ELEV_PAROLA` | `elev` / `elev` | contul elevilor |
| `AUTOLOGIN` | `1` | la pornire intră direct în contul elev |
| `TASTATURI` / `VARIANTE` | `us,ro` / `,std` | aranjamentele tastaturii (primul e implicit) |
| `ARTCRAFT` | `wordcraft gridcraft deckcraft pdfcraft` | programele ArtCraft instalate (`""` = niciunul) |
| `EXECUTANTI` | `cangurul furnica` | executanții [Cangurul](https://github.com/nazdravan/cangurul) și [Furnica](https://github.com/nazdravan/furnica) (`""` = niciunul) |
| `THONNY` / `VSCODE` | `1` / `1` | Thonny și Visual Studio Code (`0` = nu se instalează) |
| `CHROMIUM` | `1` | și Chromium, al doilea browser, cu uBlock Origin Lite (`0` = nu se instalează) |
| `LIBREOFFICE` | `1` | instalează și LibreOffice, de rezervă (în meniu, la toate programele) |
| `RESETARE` | `Desktop .local/share/Trash` | ce se reface la resetare: Desktopul și Coșul de gunoi; se pot adăuga și alte dosare, de ex. `"Desktop .local/share/Trash Downloads Documents"`; `tot` = tot contul, ca la un cont nou. Pe Q4OS implicit se reface și fundalul: `… .trinity/share/config/kdesktoprc .trinity/share/apps/kdesktop` |
| `TEMA_WIN10` | `1` | descarcă tema Windows 10 (altfel rămâne tema Mint, albastră) |
| `ACTUALIZARE` | `1` | instalează și actualizările sistemului |
| `FUNDAL_IMAGINE` | gol | imaginea de fundal: o cale sau un URL (JPEG/PNG); gol = `img/fundal.jpg` de lângă script sau de pe GitHub; `generat` = fundal albastru |

### 3. Verifică pe primul calculator

Pornește, intră ca elev și verifică: meniul Start, programele de pe Desktop, WordCraft →
salvează un fișier (trebuie să propună `.docx`), tastatura (Alt+Shift), sunetul,
internetul. Ieși din sesiune și intră din nou — schimbările trebuie să fi dispărut.

### 4. Ajustează ce văd elevii (dacă vrei)

```bash
sudo cont-elev pauza        # oprește resetarea
# ieși, intră ca elev, schimbă ce vrei (iconițe, fundal, panou), ieși
sudo cont-elev salveaza     # salvează contul elevului ca nou șablon
```

Alte comenzi: `sudo cont-elev stare`, `sudo cont-elev reseteaza` (golește acum Desktopul și Coșul), `sudo cont-elev reseteaza-tot` (tot contul revine la șablon: bara, fundalul,
setările — util dacă elevii au stricat ceva), `sudo cont-elev anuleaza` (revine la
șablonul anterior), `sudo cont-elev ajutor`.

### 5. Copiază pe celelalte calculatoare

Ca să nu repeți instalarea de 15 ori, clonează discul cu
[Clonezilla](https://clonezilla.org) (device-image pe un HDD extern, apoi
restore pe fiecare calculator). Discurile țintă trebuie să fie **la fel de mari sau mai
mari**.

**Înainte de clonare**, pe calculatorul-model:

```bash
sudo truncate -s 0 /etc/machine-id     # fiecare copie își generează propriul ID
sudo apt clean                          # imaginea iese mai mică
```

**După clonare**, pe fiecare calculator, dă-i un nume propriu:

```bash
sudo hostnamectl set-hostname pc-07
```

Alternativ, poți instala Mint pe fiecare calculator și rula scriptul pe fiecare.

## Bine de știut

- **SSD.** Cea mai mare încetinire vine de la HDD. Un SSD de 120 GB face calculatorul
  de câteva ori mai rapid; 2 GB RAM în plus (DDR3 second-hand) ajută și ele mult.
- **Browserul** consumă cea mai multă memorie: 2–3 file deschise deodată sunt maximum
  pe 2 GB.
- **Actualizările** le face profesorul, din contul lui (Manager de actualizări), de
  exemplu o dată pe lună. Pe calculatoarele clonate, din fiecare calculator.
- **Programele ArtCraft, Cangurul și Furnica** nu sunt în depozitele Mint/Debian, deci *Managerul de
  actualizări* nu le actualizează. Rulează din nou scriptul: descarcă doar versiunile noi.
  Programele ArtCraft desenează cu placa video (Vulkan, altfel OpenGL); pe plăci foarte vechi verifică
  întâi pe un calculator că pornesc.
- **Visual Studio Code** se actualizează prin apt (își adaugă singur depozitul Microsoft)
  și consumă mult: pe 2 GB RAM, cu VS Code deschis, ține browserul cu o singură filă.
  Pentru începători, Thonny e mult mai ușor.
- **Jurnalul** instalării: `/var/log/configurare-sala.log`.

## Ce se instalează unde

| Fișier | Rol |
|---|---|
| `/var/lib/cont-elev/sablon/` | profilul „curat" al elevului; la fiecare resetare se copiază din el dosarele din `RESETARE` |
| `/usr/local/sbin/cont-elev` | comanda pentru profesor |
| `/usr/local/sbin/cont-elev-la-iesire` | resetarea la ieșirea din sesiune (LightDM) |
| `/etc/systemd/system/cont-elev-reset.service` | resetarea la pornire |
| `/usr/local/bin/sala-la-pornire` | la logarea elevului: scurtături sigure pe Desktop, fundal |
| `/etc/lightdm/lightdm.conf.d/90-sala.conf` | intrare automată, resetare la ieșire |
| `/etc/default/zramswap`, `/etc/sysctl.d/90-sala-zram.conf` | zram |
| `/etc/default/earlyoom` | earlyoom |
| `/etc/udev/rules.d/60-sala-hdd-bfq.rules` | BFQ pentru HDD |
| `/etc/firefox/policies/policies.json` | setările Firefox |
| `/etc/chromium/policies/managed/sala.json` | setările Chromium |
| `/usr/share/themes/Windows-10`, `/usr/share/icons/Windows-10` | tema [B00merang Windows 10](https://github.com/B00merang-Project/Windows-10) (GPL-3.0) |

## Varianta antiX

`configurare-antix.sh` face același lucru pe **antiX 26.x full, 64 de biți**, instalat pe
disc (nu de pe stick):

```bash
sudo bash configurare-antix.sh
```

Diferențe față de Mint:

| | Mint | antiX |
|---|---|---|
| Desktop | XFCE cu temă Windows 10 | IceWM cu tema **Scoala-Win10** generată de script (bară închisă jos, ferestre albe cu butoane _ □ ✕, meniu Start întunecat) + desktop zzzfm |
| Meniul Start | Whisker Menu (implicit) | meniu simplu: Documente, Tabele, Prezentări, Desen, Internet, Fișiere, *Toate programele* |
| Paint | KolourPaint | **Drawing** (KolourPaint nu se poate instala pe antiX: are nevoie de systemd) |
| Notepad | Xed | Mousepad (pe Desktop: „Notepad") |
| Browser | Firefox, Chromium | Firefox ESR, Chromium |
| Resetarea contului | LightDM + serviciu systemd | ecranul de logare **slimski** (`sessionstart_cmd` / `sessionstop_cmd`), la intrarea și la ieșirea elevului |
| zram, earlyoom | servicii systemd | pornite de slimski înainte de logare (`/usr/local/sbin/sala-servicii`), deci merg cu orice init: runit, sysvinit, dinit, s6 |

Comanda `sudo cont-elev …`, WordCraft/GridCraft/DeckCraft,
tastatura română și Alt+Shift sunt la fel.

Setările originale ale ecranului de logare sunt păstrate în
`/etc/slimski.local.conf.inainte-de-sala`. Profesorul intră în contul lui scriind numele
în ecranul de logare (după ieșirea din sesiunea elevului).

## Varianta Q4OS

`configurare-q4os.sh` face același lucru pe **Q4OS 6.x cu desktopul Trinity (TDE), 64 de
biți**, instalat pe disc:

```bash
sudo bash configurare-q4os.sh
```

Diferențe față de Mint:

| | Mint | Q4OS |
|---|---|---|
| Desktop | XFCE | Trinity, cu aspectul Q4OS neschimbat (tema implicită, ca la administrator: bara, meniul Start Bourbon, iconițele Waterleaf); scriptul pune doar fundalul și iconițele programelor pe Desktop, câte 6 pe coloană (`ICONITE_PE_COLOANA`) |
| Meniul Start | Whisker Menu | meniul Q4OS (Bourbon), neschimbat |
| Paint | KolourPaint | KolourPaint (versiunea Trinity) |
| Notepad | Xed | KWrite (versiunea Trinity) |
| Browser | Firefox, Chromium | Firefox ESR, Chromium |
| Asistentul Q4OS de la prima logare | — | dezactivat pentru elev |
| Blocarea ecranului | dezactivată | dezactivată: butonul „Lock” din meniu rămâne, dar pentru elev nu face nimic |
| Resetarea contului | LightDM | ecranul de logare **TDM**: `/etc/trinity/tdm/Xstartup` și `Xreset` + serviciul systemd de la pornire |

Profilul elevului pornește de la cel pe care Q4OS îl dă oricărui cont nou
(`/usr/share/apps/q4os_system/share/q4os_home*.tar.gz`) plus tema implicită din
`/etc/q4os/q4base.conf` (de ex. `lsw_debonaire.tar.gz`), adică arată ca al administratorului.
Scriptul mai scrie doar fundalul și pozițiile iconițelor (`kdesktoprc`,
`kdesktop/IconPositions`), Konsole în loc de Konqueror în bara de jos, tastatura (`kxkbrc`), Dolphin și Firefox ca programe implicite și
setările programelor (VS Code, LibreOffice). Tema și iconițele Windows 10 puse de versiunile
vechi ale scriptului sunt șterse.

Fișierele originale ale TDM sunt păstrate ca `/etc/trinity/tdm/*.inainte-de-sala`.
