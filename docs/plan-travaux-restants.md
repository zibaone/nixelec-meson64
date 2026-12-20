# Travaux restants — état au 2026-10-31

> **Révision 2026-12-20 — audit transversal** (ajout daté ; les sections
> 2026-10/11 restent valables sauf mention contraire). Quatre points vérifiés
> par lecture des dépôts et de l'historique Git, **aucune mesure matérielle
> rejouée dans cette passe** :
>
> 1. **P0 — synchronisation** : les patches `meson-amvdec` 0119–0123 n'ajoutent
>    aucun mécanisme `dma_resv` / `DMA_BUF_IOCTL_IMPORT_SYNC_FILE` équivalent à
>    Cedrus. Ne pas activer le patch Kodi DRM PRIME 0005 sur Amlogic sans
>    politique de restitution propre et démontrée (`docs/vp9-explicit-fencing.md`
>    §13.3 dans `nix-v4l2-request`).
> 2. **P1 — NV12M** : `meson-amvdec` expose deux objets DMA-BUF en capture ;
>    le support FFmpeg `c011fee` n'est pas dans le pin `0d26fb9`. Dépendance
>    fonctionnelle, pas optimisation.
> 3. **Lignées v4l2-request** : `0d26fb9 → 89129` avance de 32 commits sans
>    divergence ; `52e3888 → 9194e6e` avance de 6 commits sans divergence ;
>    `52e3888` et la lignée EPERM sont divergentes. Ne pas remplacer une
>    lignée par l'autre aveuglément.
> 4. **Pin `nixelec-common`** : `3d5bb4b` verrouillé ici et dans sunxi64,
>    contre `6e37725` sur `main` (7 commits front-panel). Évolution fonction­
>   nelle ; alignement à évaluer, pas à présumer validé.
> 6. **Bump ciblé effectué le 2026-12-20** : `v4l2request`
>    `0d26fb9 → be9fdd813d6a` et `nixelec-common`
>    `3d5bb4b → 4ebbed03d288`. `nixpkgs` reste `cd4ea8d…` et `nixbian`
>    `f48054d…`. Motif : la branche `feat/h618-afbc-kodi` contient la lignée
>    EPERM dont dépendait ce dépôt (vérifié : `0d26fb9` est bien ancêtre de
>    `be9fdd8`), et les commits `nixelec-common` ajoutent les contrats
>    front-panel documentés. Vérifié : `nix flake check --no-build` x86_64
>    (RC 0) et évaluation aarch64 des `drvPath` `magicsee-n5-decode` et
>    `magicsee-n5-sd` (RC 0). **Cela ne valide ni le décodage AMFBC, ni le
>    pipeline Kodi, ni le matériel N5.**

> 5. **Correction au même audit — compression Amlogic** : la ligne « compression »
>    du tableau comparatif était incomplète. Amlogic a **deux** mécanismes
>    distincts : l'AFBC ARM graphique (`meson_osd_afbcd`, GXM/G12A) et la
>    **compression vidéo AMFBC** (`DRM_FORMAT_MOD_AMLOGIC_FBC`, layouts
>    `BASIC`/`SCATTER`), documentée sur GXL/S905X et reprise par nos patches
>    `0118` (UAPI `V4L2_PIX_FMT_AM21B/AM21C`), `0119` (corps/en-tête AMFBC,
>    scanout VD1 en `DRM_FORMAT_YUV420_10BIT + MOD_AMLOGIC_FBC(SCATTER)`) et
>    `0122` (HEVC). Ne pas en conclure que le chemin est opérationnel : voir la
>    section AMFBC ci-dessous.
# Travaux restants — état au 2026-10-31

> **Révision 2026-10-31** : l'installation sur eMMC est faite et le boîtier
> démarre seul (voir `boards/magicsee-n5.md`) ; quatre dettes de la chaîne
> d'amorçage sont ajoutées en C5–C8. Les lignes B, C et D du 28/10 restent
> valables sauf mention contraire.
>
> **Révision 2026-11-01** : la N5 est passée **mainline** (BL33 2027.01,
> mesuré), l'IR et la LED sont réglées côté HavenOS. Deux dettes ajoutées :
> **C9** (l'installateur ne sait plus installer une cible vendor) et **C10**
> (hook de persistance de la charge utile vendor).

> **Exécution** : le découpage en worktrees, les critères d'acceptation de C5–C8
> et l'ordre de la prochaine session sont dans `HavenOS/HANDOFF.md`, section
> « Prochaine session — vague parallèle ».

> Ce qui est qualifié, ce qui manque, dans quel ordre, et ce qui peut être mené
> en parallèle sans se battre pour la machine. Les mesures et les causes sont
> dans `docs/diagnostics/` ; cette note ne fait que planifier.

## AMFBC — chantier à ouvrir (2026-12-20)

### Ce qui est vérifié ici

- `patches/kernel/meson64-vdec-7.0/amlogic-0118-…` définit
  `V4L2_PIX_FMT_AM21B` (`BASIC`) et `V4L2_PIX_FMT_AM21C` (`SCATTER`).
- `amlogic-0119-…` calcule les tailles de corps/en-tête AMFBC, expose un plan
  d'en-tête de compression pour `AM21C` et documente le scanout VD1 via
  `DRM_FORMAT_YUV420_10BIT` avec `DRM_FORMAT_MOD_AMLOGIC_FBC(SCATTER)`.
- `amlogic-0122-…` propose `AM21C` en capture HEVC.
- `DRM_FORMAT_MOD_AMLOGIC_FBC` est présent dans les en-têtes DRM des noyaux
  disponibles localement ; à confirmer sur le pin 7.0.14 de meson64 avant
  d'en déduire une compilation réussie.
- `nix-v4l2-request` ne contient **aucune** occurrence de `AM21C` ni de
  `DRM_FORMAT_MOD_AMLOGIC_FBC` (grep dans les patchs, docs et options Nix) :
  le transport FFmpeg/Kodi manque, côté consumer.
- L'audit précédent disait « sensible aux pins » pour `NV12M` et rangeait la
  compression sous `AM21B/AM21C` sans préciser le chemin AMFBC. Il est corrigé
  ici : le bloc matériel existe déjà dans nos patchs VPU ; la dette est le
  transport complet et la mesure, pas l'ajout du bloc.

### Cible

```
meson-amvdec → tampon AMFBC (DMA-BUF) → DRM PRIME
  + DRM_FORMAT_MOD_AMLOGIC_FBC(layout, options)
  → VD1 / FBC decoder → compositeur vidéo → HDMI
```

### Ordre de travail

1. Confirmer sur le noyau 7.0.14 réellement piné : modifier DRM, formats
   `AM21B/AM21C`, et que le pilote Meson accepte le scanout compressé sur
   S905L/GXL — séparer `BASIC` et `SCATTER`, 8 et 10 bits.
2. Mesurer ce que `meson-amvdec` expose réellement en `ENUM_FMT` capture sur la
   N5 : `NV12M` et/ou `AM21C`, et quels codecs.
3. N'ajouter le transport dans FFmpeg/Kodi qu'après cette mesure : modifier,
   nombre d'objets DMA-BUF, en-tête et corps, fences. Ne pas réutiliser tel
   quel le patch DRM PRIME 0005 de la lignée Cedrus.
4. Contrôle visuel et compteurs : aucune corruption, aucun timeout, zéro faute
   IOMMU. Tant que ces mesures n'existent pas, AMFBC reste expérimental.

### Périmètre conceptuel

Partager avec sunxi64 un **contrat** de buffer compressé — identité du
producteur, modifier/layout, objets DMA-BUF, état de synchronisation, remontée
d'erreurs — mais pas le mécanisme : Allwinner AFBC/DE33/FBD et Amlogic
AMFBC/VD1 ont des registres, formats et règles de restitution propres.

## 1. Qualifié — ne pas refaire

- Boot NixOS 26.05 sur S905L via le U-Boot vendor (image SD, console `ttyAML0`).
- VPU stateless `meson-amvdec` : H.264, HEVC et VP9 **bit-exacts** en CLI,
  MPEG-2 correct (PSNR 68 dB) mais plus lent que le logiciel.
- Kodi en kiosque : GBM, lima en 1080p60, `CDVDVideoCodecDRMPRIME` actif,
  `/dev/video0` tenu pendant la lecture, zéro erreur.
- HDMI : EDID 256 octets, détection réelle (le câble était la cause du silence).
- Réseau : lien direct et SSH de qualification (`lab-ssh`, non versionné).
- **WiFi QCA9377 complet** (2026-10-28) : `ath10k_sdio` chargé, firmware
  `WLAN.TF.1.1.1-00061-QCATFSWPZ-1`, association 2,4 GHz, **IPv4 par DHCP**
  (`192.168.1.21/24`, `proto dhcp`), IPv6 SLAAC, ping passerelle 0 % de perte.
- **Débit WiFi mesuré** (hôte lui aussi en WiFi, donc plancher) : 38,6 Mbps en
  réception, 14,9 Mbps en émission. Suffisant pour du 1080p H.264.
- **Audio HDMI** (2026-10-29) : l'AIU n'expose qu'un PCM applicatif et
  aiguille ensuite vers le HDMI, l'ACODEC ou le SPDIF par le sélecteur
  `AIU HDMI CTRL SRC`, qui vaut `DISABLED` au boot — tout partait donc vers
  l'analogique. Sur `I2S`, le son sort. La rétractation du 2026-10-28 est
  levée ; voir B3 et `docs/diagnostics/n5-audio-hdmi-2026-10-29.md`.
- **CEC** : `meson-ao-cec` obtient l'**adresse physique `2.0.0.0`** de la TV
  (entrée HDMI 2) et une adresse logique — la poignée de main CEC fonctionne.
  Reste l'usage fonctionnel (télécommande du téléviseur).

## 2. Manques

### A. Reproductibilité — bloquant, avant tout le reste

| # | manque | preuve du défaut | coût |
|---|---|---|---|
| A1 | ~~branche non poussée~~ — **fait le 2026-10-28** | publiée sur `zibaone/nixbian` branche `feat/meson64-vdec-7.0`, commit `d83bbf83`, rejoué sur l'historique public (`public-sync`) et non poussé depuis l'arbre privé : le commit « retirer le `schedule:` mort de kernel-cache sur le privé » n'est pas publié, il ne concerne que la CI privée. Les 12 fichiers du commit vdec passent (patchs `amlogic-0118..0128`, `series.conf`, `overrides.json`, `platform_patches.json`). | fait |
| A2 | ~~`flake.lock` sur l'ancien rev~~ — **fait le 2026-10-28** | input pointé sur `github:zibaone/nixbian/feat/meson64-vdec-7.0`, lock sur `d83bbf83`. Plus besoin de `--override-input`, l'avertissement a disparu, et l'éval du dépôt voit bien les **7** patchs amvdec. Contrôle de fidélité : les deux arbres source (`path:` local vs `git` public) sont identiques fichier par fichier ; seul `.git` diffère, ce qui explique un `drvPath` distinct sans différence de contenu. | fait |

### B. Fonctions absentes ou non validées

| # | manque | état mesuré | coût | lane |
|---|---|---|---|---|
| B1 | **WiFi QCA9377** — *cause identifiée, correctif appliqué* | l'arbre de modules subit un élagage **deny-by-default** (`prune_modules.py` : socle par préfixe + alias `of:` du DTB + liste `--keep`). `drivers/net/wireless/` n'est ni dans le socle ni dans la liste, et le QCA9377 est un périphérique **SDIO** : son alias `sdio:c*v0271d0701*` n'est jamais lu (seuls les `of:` le sont), et le DTB p212 déclare `mmc@70000/wifi@1` **sans `compatible`**. 4450 modules compilés → 1723 conservés. Le `modules.order` recopié verbatim fait croire à tort que le module est là. | `ath10k_sdio` ajouté à `extraKeep` (fermeture : ath10k_core, mac80211, cfg80211, ath, rfkill, libarc4). **Validé le 2026-10-28** : `wlan0` apparaît, firmware `WLAN.TF.1.1.1-00061-QCATFSWPZ-1` chargé, `rfkill` voit `phy0`. Reste : l'image n'embarque **aucun supplicant** (`wpa_supplicant`/`iw` ajoutés depuis). Le message `failed to fetch board data … board-2.bin` suivi de `board_file api 1 crc32 544289f7` est le comportement **normal** de ce chip en mainline : `board-2.bin` ne contient que 37 entrées `bus=pci` et zéro `bus=sdio`, et le fichier d'`armbian/firmware` fait exactement la même taille (304 308 o) — il n'apporte rien. Le repli sur `board.bin` fonctionne (confirmé sur la liste ath10k par l'auteur LibreELEC). Un board file propre à la carte ne peut venir que du firmware vendor Android. | **validé sur carte** : association, IPv4 DHCP, IPv6, débit 38,6/14,9 Mbps |
| B2 | **télécommande IR — résolu** (2026-11-01) | `rc0` actif, mais deux défauts distincts : (1) le câblage IR du profil kiosque HavenOS était sous `board == "orangepizero3"`, donc sur la N5 ni keymap, ni oneshot `ir-keymap`, ni `ir_nec_decoder` chargé — `rc0` restait en `[lirc]` brut ; (2) `event0` restait `ID_INPUT_POINTINGSTICK=1` sans siège, et la règle udev doit matcher `ATTRS{name}=="meson-ir"` (`meson-ir/input0` est `input_phys`, pas `name`). La télécommande émet du **NECX `0x02FE`**, déjà décrit par `clone.toml` — MUTE corrigé à `0x2fe43`. | corrigé côté HavenOS (`kodi-standalone.nix`, `clone.toml`) ; rendu durable par régénération des autoscripts (`init=` = nouveau toplevel), un `nixos-rebuild switch` ne survivant pas au reboot du vendor U-Boot. Détail : `docs/boards/magicsee-n5.md` | — |
| B3 | **audio HDMI — résolu** (2026-10-29) | Ce n'était ni un module manquant ni un ordre de sonde : `gx-card` ne crée un PCM que pour les DAI dont le nom contient « FIFO », donc **un seul PCM est le comportement normal** ; le HDMI est un back-end (`dai-link-2`). Tout était en place — `eld#2` identifie la TV (SAMSUNG, 6 SAD), `i2s-hifi` est enregistré, les widgets `AIU HDMI I2S IN` / `HDMITX I2S Playback` / `HDMITX TX` sont `On` pendant la lecture, PCM `RUNNING` en `S24_LE` 48 kHz. Le flux était détourné par `AIU HDMI CTRL SRC` (numid 14), à `DISABLED` ; `PCM` (1) ne donne rien, **`I2S` (2) donne le son**. Le `softdep` tenté la veille n'avait aucun effet et a été retiré. | corrigé par `systemd.services.meson-hdmi-audio-route` dans `modules/family/meson64.nix` ; **validé le 2026-10-29** après démarrage à froid : service `success`, sélecteur à `I2S` sans intervention, 440 Hz entendu | — |
| B4 | **CEC** — *lien validé, usage fonctionnel non* | `cec-ctl -S` le 2026-10-28 : pilote `meson-ao-cec` 7.0.14, capacités `Logical Addresses / Transmit / Passthrough / Connector Info`, **adresse physique `2.0.0.0`** obtenue de la TV, adresse logique `0x2`. La poignée de main CEC fonctionne ; il reste à faire piloter Kodi par la télécommande du téléviseur | 2–3 h, config Kodi + test TV | board + code |
| B5 | **HEVC 4K — résolu** (2026-10-29) | 3840×2160 HEVC décodé par le VPU, **bit-exact** (`88cd8f3c…` identique au logiciel sur 10 images) et lu sans saccade dans Kodi (`CDVDVideoCodecDRMPRIME`, GUI 1080p60, 0,55 cœur de CPU sur 15 s). **Piège de mesure** : `-benchmark` en CLI donne 8,4 i/s, non pas à cause du VPU mais parce que la pipeline ramène chaque image 4K en mémoire système (~3 Go de copies) ; le rendu Kodi est en zéro-copie. La CMA de 256 Mio suffit (`CmaFree` encore 251 Mio après décodage). | — | — |
| B6 | **suspend / thermique** | jamais testés ; GXL throttlé au-delà de ~80 °C. **Placé après l'unification HavenOS** (décision du 2026-10-29) : pas de sens à qualifier une image qui change de dépôt | 2 h | board |
| B7 | **kiosque en 576p si la TV est en veille au boot** | `video=HDMI-A-1:1920x1080@60` ne s'applique que si le connecteur est détecté **au démarrage** : TV en standby ⇒ pas d'EDID ⇒ repli `720x576@50`, et **ça ne se rattrape pas à chaud** (re-détection par `echo detect` sur `card0-HDMI-A-1/status` puis redémarrage de Kodi : toujours 576p ; seul un reboot TV allumée restaure le 1080p). Constaté le 2026-10-29 pendant le test 4K. | à corriger : re-probe du connecteur sur hotplug (règle udev + redémarrage de Kodi) ou ne plus forcer le mode et laisser Kodi choisir | board + code |

### C. Dettes de code

| # | dette | coût | lane |
|---|---|---|---|
| C1 | `kodi` → `kodi-kiosk` (parité de fermeture avec sunxi64) | 30 min + build | build |
| C2 | couche kiosque neutre — **plan établi, 5 commits sur 4 dépôts** : C1 créer `nixelec-kiosk` (copie verbatim + le XML CEC qui voyage avec le module), C2 ré-export depuis `nixelec-sunxi64` (aucune rupture), C3 `HavenOS` (import + `wifi-uwe5622` conditionnel + **réinjecter les overlays `v4l2request`**, sinon −149 Mio de trim et chemins de store différents), C4 `nixelec-meson64` (supprimer le doublon en conservant `vdecFirmware`, `hardware.graphics`, `video=`, getty), C5 hôte N5 dans HavenOS — **fait le 2026-10-29** : `nixelec-kiosk` créé, cartes kiosk-free, hôte N5 dans la flotte ; l'input `nixelec-kiosk` a été retiré depuis (le kiosque n'est consommé que par HavenOS) | 1 j | fait (`7fbb29a`) |
| C3 | routage MPEG-2 vers le logiciel dans Kodi (le VPU est plus lent) | 1 h de config | papier |
| C4 | `docs/branches.md` et les statuts de README à réaligner sur les mesures | 30 min | papier |
| C5 | **la eMMC démarre sur la charge utile de la SD** — le même script était posé sous `s905_autoscript` (mmc 0 = SD) et `emmc_autoscript` (mmc 1 = eMMC), et il commençait par `fatload mmc 0:1` avec repli `mmc 1:1`. **Épinglage fait** (`594c4fe`) : deux scripts engendrés par la même fonction, chacun épinglé à son numéro de mmc, sans repli ; charge utile 11 fichiers, 127 085 196 o (contre 190 605 717). **Mesuré sur la N5 le 31/10 — et le cas croisé n'est PAS réglé.** Sans carte : `reading emmc_autoscript` → `Booting NixOS from mmc 1:1`, racine `/dev/mmcblk1p2`, 0 unité en échec. Avec carte : `[mmc_init] mmc init success` (×2), `reading s905_autoscript` → `Booting NixOS from mmc 0:1`, et `root=LABEL=NIXOS_SD` résout sur **`/dev/mmcblk0p2`** — la boîte tourne alors le système de la carte (`glxnsrfm…`), avec `havenos-secrets` et `wait-online` en échec et **plus de WiFi**. Cause : le `bootcmd` du vendor choisit le média **avant** d'exécuter quoi que ce soit (SD d'abord si `mmcinfo` réussit) ; aucun contenu d'autoscript sur la eMMC ne peut s'y opposer. Trois sorties : **(a)** slot vide dès que la eMMC est le système de référence — retenu par défaut et documenté ; **(b)** tout SD préparé porte un `s905_autoscript` « forwarder » qui charge depuis `mmc 1:1` (la carte devient une clé ; demande une troisième variante dans `n5-boot.nix` et un mode de `havenos payload`) ; **(c)** modifier `bootcmd` par l'env U-Boot (`saveenv`) — risque de brique, à ne pas tenter sans secours en place. **Arbitré le 31/10 : (a), redéfini.** Règle retenue : **une carte qui porte une structure d'amorçage est prioritaire sur la eMMC, et c'est accepté** — c'est le comportement du chargeur et il correspond à l'usage. Une carte de **média** (données, FAT/ext4 sans `s905_autoscript`) n'a pas cette structure : elle est inoffensive et peut rester dans le lecteur. Ce qui reste à savoir : une carte **amorçable** laissée en place démarre son propre système et sa propre racine si elle porte `LABEL=NIXOS_SD` (même nom d'hôte, pas de secrets, pas de WiFi) — mesuré | clos par doctrine | mesure |
| C6 | **`uImage.multi` encore produit** (63,5 Mo) alors que l'autoscript ne s'en sert plus, et c'est exactement le fichier qui dépasse le seuil de lecture FAT cassé (> 38 Mo). **Fait** (`594c4fe`) : retiré de `mkBootFiles` ; plus aucun fichier au-dessus de 38 Mio dans la charge utile | fait | build |
| C7 | **image d'installateur à 4,46 Gio** : elle embarque la fermeture cible (2,50 Gio) pour installer hors ligne et ne tient pas sur une carte de 3,8 Gio. **Forme retenue (2026-10-31, décision utilisateur)** : une image « bootstrap » sous 2 Gio, **alignée sur le provisioning** — même `havenos-image`, même unité `havenos-secrets`, même contrat, donc `havenos provision` s'y applique sans code spécifique et les secrets survivent au switch (ils sont sur la partition ext4). Elle n'est hors ligne **que** pour le cas où le kiosque s'installe lui-même. Contraintes : le kiosque doit voyager par le réseau (`nixos-rebuild switch --target-host` depuis le poste, HavenOS étant privé), et **C8 doit exister d'abord** — sans la commande qui repose la charge utile, le boîtier redémarre sur le bootstrap. **Construite et mesurée le 2026-10-31** : `aml-s9xx-box-bootstrap`, image décompressée 1 547 853 824 o (1,44 Gio), `.zst` 350 496 285 o, fermeture 894 Mo, aucun `glxnsrfm` ; `zramSwap` coupé en plus des quatre leviers (module élagué, sinon 90 s d'attente et une unité en échec). Reste à valider : écriture sur média et boot ; le boot **USB** de la N5 (la ROM essaie SPI → eMMC → NAND → SD → USB, mais seule la SD et la eMMC ont été mesurées) | construit, non validé sur média | build |
| C8 | **charge utile épinglée** : un `nixos-rebuild switch` réussit mais le boot repart sur l'ancien `init=`. Il faut regénérer `havenos-n5-boot-payload`, le copier sur `NIXOS_BOOT` et rebooter. **Fait côté code** (HavenOS `60e44f4`) : `havenos payload` construit, exige `init=` = `<toplevel>/init`, copie la fermeture **avant** d'écrire, puis relit et compare les sha256. `--dry-run` exercé sur la N5 ; l'écriture réelle reste un geste opérateur | fait (code) | code |
| C9 | **installateur : deux schémas d'amorçage** — le code actuel exige `extlinux/extlinux.conf`, supprime `boot.scr` et écrit le BL33 **inconditionnellement** : il ne sait plus installer une cible **vendor**, alors que c'est le cas de toute unité fraîche (bootstrap C7) et de toute unité dont le BL33 n'a pas été prouvé. Spec : `docs/specs/03-installateur-deux-schemas.md`. Forme proposée : option `nixelec.bootloader = "vendor" \| "mainline"` (extlinux + montage `/boot` + forme de la charge utile), `install.sh --vendor/--mainline` avec refus croisé, branche vendor qui génère `uImage`/`uInitrd`/autoscripts/`uEnv.ini` depuis `/mnt/n5/nix/store`, `ubootTools` ajouté à la fermeture | 1 j + 1 unité sacrifiable | code |
| C10 | **hook vendor** — sur une cible restée vendor, `switch` est perdu au reboot (le vendor ne lit pas extlinux). Un oneshot après activation reconstruit la charge utile depuis `system.build.toplevel` et la recopie sur `NIXOS_BOOT`, avec vérification de `init=` et des sha256. S'appuie sur `havenos payload` (C8). C'est la réponse générique pour toute carte meson64 dont le chargeur ne lit pas extlinux | 2–3 h | code |

### D. Risques de fond

| # | risque | coût |
|---|---|---|
| D1 | HEVC `EXT_SPS_ST_RPS` absent de la série FFmpeg 6.1.6 | **chiffré : ≈ 9 h (7–13) de rebase** vers 7.1.5, dont 4 h de vraie API HEVC (`HEVCParamSets` perd `ps.pps/sps`, `h->ref` → `cur_frame`, DPB par couche), **plus le blocage Kodi** : le pin ne contient que Kodi 21.3, construit contre `libavcodec 60` → il faudrait un Kodi 22 vendorisé. **Verdict : ne pas y aller.** Le contrôle existe déjà côté noyau ; seul l'émetteur manque côté FFmpeg, et `ShortTermRPS` de 6.1 porte déjà tous les champs nécessaires : ~60–120 lignes, **3–5 h**, sans bump ni Kodi. À déclencher seulement si un flux l'exige. |
| D2 | plancher CPU du VPU : trafic mémoire (3,1 Mio/image, DMA non cohérent, pas d'IOMMU sur GXL), 0,83 × temps réel à 1080p | non prioritaire, gain attendu < 20 %, effort élevé |
| D3 | **compatibilité 1 Gio (boîtes à 1 Go)** : besoin mesuré à 1080p = 906 Mo (340 système + 566 Kodi) **plus** 137 Mo de CMA, contre 896 Mo de `MemTotal` au mieux avec `cma=128M`. Il manque ~150 Mo. Leviers et pièges : [`docs/empreinte-memoire.md`](../empreinte-memoire.md) | L2 (mode 720p, dans la charge utile) d'abord, puis L3 (tampons) |
| D4 | **correctif H.264 à proposer à LibreELEC** — `codec_h264_stop()` ne libère pas `h264->scan_copy` : 4 Mio de mémoire noyau par session de décodage matériel, mesurés sur la N5 (+12 432 ko sur trois sessions avant, +16 ko après). Correctif appliqué et déployé ici ; la contribution amont reste à envoyer. Dossier complet : [`docs/upstream/pr-libreelec-h264-scan-copy.md`](upstream/pr-libreelec-h264-scan-copy.md) | 2 h (rédaction + envoi) ; forme ouverte : amender `amlogic-0121` ou patch `0130` (leur `0129` est pris) |

## 3. Trois lanes, une règle chacune

| lane | contenu | règle |
|---|---|---|
| **build** | tout `nix build` (noyau, image, Kodi) | **un seul à la fois** : deux builds simultanés se partagent `max-jobs`, expirent et ralentissent le premier |
| **board** | toute expérience sur la carte | **une seule à la fois** : il n'y a qu'un boîtier, et un reboot invalide l'état des autres essais |
| **papier** | refactor, docs, CI, keymaps, études d'impact | illimitée : aucun conflit machine |

## 4. Vagues

**Vague 1 — parallèle, sans build ni carte**
C9 (spécifier l'installateur deux schémas, `docs/specs/03-installateur-deux-schemas.md`) · D1 (étude d'impact du rebase FFmpeg 7.x, sans compiler) · B7 (le correctif du mode d'affichage se conçoit sans le boîtier).

**Vague 2 — la couche kiosque d'abord**
C2 (migration vers HavenOS : 3 dépôts, commits séparés). C'est le prérequis du reste : inutile de qualifier un boîtier sur une image qui va changer de dépôt.

**Vague 3 — après l'unification HavenOS**
B6 (thermique ~40 min ; suspend : à clore par une mesure négative assumée) · B4 (CEC) · C1/C3 (finitions) · C5–C10 (chaîne d'amorçage). L'**installation eMMC** de cette vague est faite (2026-10-31) : le boîtier démarre seul depuis sa eMMC, sans carte SD ; C9/C10 restent ouverts (installer vendor, hook de persistance).

## 5. Découpage en subagents

**Sûr en parallèle** — contexte isolé, aucune ressource partagée : audits de code
et d'options, rédaction de notes, préparation de keymaps IR, étude d'impact d'un
rebase, revue de configuration CI, inventaire des écarts doc↔mesures.

**À ne jamais paralléliser** — `nix build` (store + `max-jobs`), accès à la
carte (un seul boîtier), réécriture simultanée des mêmes fichiers.

**Règle de sortie** : chaque subagent rend un artefact vérifiable — chemin de
fichier, diff, commande reproductible. Un « c'est fait » sans preuve ne se
vérifie pas, et un rapport de subagent est un témoignage, pas une mesure : ce
qui touche un dépôt ou la carte se revalide ici avant d'être annoncé.

## 6. Corrections apportées aux documents d'architecture

L'étude de la migration a relevé trois affirmations fausses dans la décision
`couche-kiosque-neutre.md`, corrigées sur place :

1. **« Trois plateformes font déjà tourner le même profil »** — faux pour le N5 :
   `nixelec-meson64` n'importe pas `kodi-standalone.nix` et utilise son propre
   `modules/system/kodi.nix`. Le profil ne tourne que sur `n150-kodi` et
   `orangepizero3-edge-kodi`.
2. **« `kodi-gbm.nix` : aucune référence SoC hors commentaires »** — faux en
   code : `boot.kernelModules = [ "dw-hdmi-cec" ]`, `card0-HDMI-A-1` par défaut,
   `/dev/cec0`, watchdog calibré sur `sunxi-wdt`. La couche n'est pas neutre,
   elle est **dw-hdmi**. Sur meson64 le pilote CEC s'appelle `cec-meson-ao` :
   la migration doit **paramétrer** le CEC (option), pas seulement déplacer le
   fichier.
3. **« 111 lignes »** pour le module meson64 — 125.

Conséquence sur le plan : C1 n'est pas une copie pure, c'est une copie **plus
une mise en option du pilote CEC**. Le critère d'acceptation « grep SoC vide »
devient donc atteignable, mais il exige ce travail.

> **Note 29/10** — l'historique de `nixelec-meson64` a été réécrit pour
> purger une MAC complète (reste l'OUI Amlogic, public). `main` porte
> désormais la lignée de travail ; l'ancienne lignée publique est au tag
> `pre-kiosk-public`. Les hashes cités avant cette note
> (`4505279`, `a44c57f`…) valent `7fbb29a`, `0e91211`…
