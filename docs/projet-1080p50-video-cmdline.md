# Projet — 1080p50 au démarrage sur meson GXL (`video=` et mode progressif)

> **Statut** : proposé, non implémenté. **Date** : 2026-11-28.
> **Cible** : N5 (S905L, GXL), noyau 7.0 de la famille `meson64`.
> **But** : que `video=HDMI-A-1:1920x1080@50` sélectionne le mode **progressif**
> 1080p50 (et non le 1080i50), pour l'IPTV 50 fps en 1:1.

## 1. Symptôme mesuré (N5, TV 4K, 2026-11-28)

| observation | valeur |
|---|---|
| cmdline | `video=HDMI-A-1:1920x1080@50` dans `/boot/extlinux/extlinux.conf` |
| mode DRM effectif | `mode: "1920x1080i": 50, 74250` (entrelacé) |
| modes EDID disponibles | `1920x1080` (progressif) **et** `1920x1080i`, les deux présents |
| log Kodi | `Found resolution 1920x1080 with 1920x1080 @ 50.000000 Hz` puis `…1920x1080i @ 50.000000 Hz` — `Display 1920x1080i @ 50` |
| flips DRM | 50,2/s (le 50 Hz tient) |
| CPU `kodi.bin` | 61,4 % + 5,5 % PipeWire — identique au 60p (63,1 % + 6,2 %) |

Le 1080p50 existe donc dans l'EDID et le 50 Hz ne coûte rien ; seul le **choix du
mode** est faux. L'image est entrelacée (le GUI 1080p rendu sur un affichage
1080i), ce qui n'est pas le but.

## 2. Cause

L'appariement de `video=` se fait dans `drm_helper_probe_add_cmdline_mode()`
(`drivers/gpu/drm/drm_probe_helper.c`) : il compare `hdisplay`/`vdisplay` et
`drm_mode_vrefresh()` mais **ignore `cmdline_mode->interlace`**. Les deux modes
1920x1080@50 (progressif et entrelacé) passent donc le filtre ; le premier de la
liste des modes sondés est marqué `DRM_MODE_TYPE_USERDEF`, et c'est
l'entrelacé quand l'EDID le liste en premier. Le parseur
(`drm_mode_parse_command_line_for_connector`, `drm_modes.c`) remplit bien
`interlace`, mais la sonde ne le lit pas.

Vérifié sur l'arbre 7.0.14 (`linux-458c607`) : `drm_mode_create_from_cmdline_mode`
n'est appelé qu'en dernier recours (aucun mode sondé ne correspond), donc le
bug est bien dans la boucle de la sonde, pas dans la conversion.

C'est un défaut générique du matching, pas un problème meson : il se manifestera
sur toute sortie dont l'EDID liste l'i50 avant le p50.

## 3. Correctif proposé

Le correctif est unique (4 lignes) : comparer `cmdline_mode->interlace` au
drapeau du mode candidat dans la boucle de `drm_helper_probe_add_cmdline_mode()` :

    if (cmdline_mode->interlace !=
        !!(mode->flags & DRM_MODE_FLAG_INTERLACE))
            continue;

`cmdline_mode->interlace` est rempli par le parseur (`@50` ou un mode nommé ⇒
false ; suffixe `i` ou option `interlace` ⇒ true). La piste
`DRM_MODE_MATCH_FLAGS`/`drm_mode_match()` est écartée : elle concerne les modes
de la cmdline convertis en `drm_display_mode` (dernier recours), pas la boucle
de sélection en cause ici.

Patch écrit : `patches/kernel/meson64-vdec-7.0/0070-drm-probe-helper-match-cmdline-interlace.patch`
(`git apply --check` OK sur `linux-458c607`, noyau 7.0.14, offset 0).

### 3.1 Emplacement (décidé 2026-11-28)

Le patch est du **DRM générique**, mais le modèle B (AGENTS.md) ferme les deux
extrémités :

- **`nixelec-common`** : « zéro patch noyau » par conception. Y poser un patch
  casserait la séparation contrats / familles ; une option de politique
  (`nixelec.drm.preferProgressive`) sans patch serait un contrat creux.
- **`nixbian`** : c'est l'export **vanilla** Armbian ; `metadata/nix/patches` est
  généré par `just refresh-metadata`. Un patch local y serait écrasé au prochain
  refresh et ferait mentir la propriété « vanilla ». Le nixbian ne le reçoit que
  **via l'amont Armbian**, donc après acceptation drm-misc.

Donc : **les familles** (`nixelec-meson64` + `nixelec-sunxi64`), qui composent la
série Armbian plus leurs patchs famille/board (`extraPatches` de
`metadata/nix/library.nix`). Conséquence assumée : **deux copies** du même patch
de ~10 lignes, même nom, mêmes octets, testées sur les deux familles.

Ordre : (1) soumettre le correctif à drm-misc (générique, bug réel) ; (2) en
attendant, backport identique dans les deux familles.

### 3.2 Périmètre croisé avec `nixelec-sunxi64`

- Le **userspace** V4L2 (`nix-v4l2-request` : FFmpeg `v4l2_request`, Kodi
  DRMPRIME) est **commun** aux deux familles ; le driver noyau ne l'est pas
  (`meson-amvdec` vs `cedrus`).
- Ce patch-ci est dans le **DRM générique** (`drm_modes.c`), donc applicable aux
  deux noyaux sans dépendre du VPU : c'est ce qui justifie le backport dans les
  deux familles et, à terme, l'amont.
- Bénéfice commun : les H618 ont le même EDID 4K et le même kiosque 1080p60 ; le
  choix i50/p50 y est identique. Un patch testé sur la N5 doit être rejoué sur un
  H618 avant de le considérer acquis pour les deux.

## 4. Implémentation

**Fichiers**
- Créer : `patches/kernel/meson64-vdec-7.0/NNNN-drm-cmdline-mode-interlace.patch`
  (le répertoire est déjà celui que `parts/modules.nix` passe en `extraPatches` ;
  le nom reste `meson64-vdec-7.0` même si le patch est DRM — le répertoire est
  l'unique série noyau de la famille, le renommer est un changement séparé).
- Aucune modification de `parts/modules.nix` : `patchNames` ramasse tout `*.patch`.

**Tâches**

1. ~~Récupérer l'arbre noyau exact~~ — fait : `kernelSrcs.meson64-edge` =
   `linux-458c607` (7.0.14).
2. ~~Écrire le patch~~ — fait : `0070-...patch`, `git apply --check` OK.
3. Build aarch64 : `nix build .#nixosConfigurations.<hôte>.config.system.build.toplevel`
   avec `--override-input` si nécessaire ; en CI ARM ≈ 1 h, en local x86 le
   `crossKernel` compile en cross (pas de qemu pour le noyau, seulement pour
   l'image) — mesurer le temps réel, ne pas promettre 50 min.
4. Déployer sur la N5 avec `video=HDMI-A-1:1920x1080@50` (extlinux, backup
   préalable) et mesurer.
5. Si concluant : mettre à jour `video=` du profil kiosque pour la N5 (ou un
   réglage par hôte), et documenter la contrepartie 30/60 fps.

**Vérification**
- `grep -o 'mode:[^,]*' /sys/kernel/debug/dri/0/state` → `mode: "1920x1080": 50, 148500` (progressif, 148,5 MHz).
- flips DRM ≈ 50,2/s ; `kodi.bin` ≈ 61 % + PipeWire 5,5 %.
- log Kodi : `Display 1920x1080 @ 50.000000 Hz` (sans `i`).
- canal 288410 : lecture 50 fps, 0 sync, 0 stall.

## 5. Critères d'acceptation

- [ ] Le mode effectif au boot est **progressif** 1080p50 (le debugfs ne dit plus `1920x1080i`).
- [ ] Le 60p reste le défaut quand `video=…@60` (aucune régression du mode par défaut).
- [ ] Les autres modes de la liste (4K, 720p, 1024x768) restent sélectionnables.
- [ ] La lecture 1080p50 ne régresse pas (CPU, 0 erreur, flips).

## 6. Risques et limites

- **Pas de switch dynamique** : à 50 Hz fixes, le contenu 30/60 fps (YouTube)
  judderera. C'est acceptable pour l'IPTV 50 fps, pas pour un usage mixte —
  le second chantier (`nix-v4l2-request/docs/projet-switch-refresh-kodi-gbm.md`)
  traite ce point.
- **Régression noyau** : le patch touche un chemin générique (cmdline DRM) ; le
  tester sur un second mode (`@60`) et sur un autre hôte meson (si disponible).
- **Cycle de build** : c'est le coût réel (CI ARM ~1 h), pas le patch.

## 7. Références

- Mesures détaillées : couche privée, `docs/diagnostics/n5-perf-couches-20261128.md` §11.2.
- Comportement Kodi associé : `nix-v4l2-request/docs/fenetrage-kodi-gbm.md`,
  section « Modes d'affichage ».
- Le 50 Hz est gratuit côté charge (même CPU que le 60p) : ce chantier ne vise
  que la qualité d'image (1:1), pas la performance.
