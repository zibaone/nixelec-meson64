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

Le parseur de `video=` du noyau (`drm_mode_parse_command_line_for_connector` /
`drm_mode_match`, `drivers/gpu/drm/drm_modes.c`) apparie le mode de la cmdline
sur les **timings** (largeur, hauteur, rafraîchissement) sans comparer le
drapeau `DRM_MODE_FLAG_INTERLACE`. Les deux modes 1920x1080@50 ont les mêmes
timings ; le premier apparié gagne, et c'est l'entrelacé. Le drapeau
progressif/entrelacé est porté par la cmdline (`cmdline_mode->interlace`) mais
n'entre pas dans le test.

C'est un défaut générique du matching, pas un problème meson : il se manifestera
sur toute sortie dont l'EDID liste l'i50 avant le p50.

## 3. Correctif proposé

Deux variantes, à trancher à l'implémentation (le noyau exact est le 7.0 de
`nixbian`, arbre `meson64-edge`) :

1. **Comparer le drapeau** dans la boucle d'appariement de la cmdline :
   `if (cmdline_mode->interlace != !!(mode->flags & DRM_MODE_FLAG_INTERLACE)) continue;`
   puis le test de timings habituel. C'est le plus lisible et le plus sûr.
2. **Ajouter `DRM_MODE_MATCH_FLAGS`** à l'appel `drm_mode_match()` (le drapeau
   est déjà géré par le helper) — à condition que le mode de la cmdline porte
   bien le drapeau (à vérifier dans l'arbre 7.0 : `drm_mode_parse_cmdline_res_mode`
   remplit `cmdline_mode->interlace`, pas forcément `cmdline_mode->mode.flags`).

La variante 1 est recommandée : elle ne dépend pas du remplissage des flags du
mode synthétique. Le patch est de l'ordre de 5-10 lignes et **générique**
(candidat amont `drm-misc`), donc à terme dans `nixbian` plutôt que dans la
couche famille — mais pour le test, il vit dans `nixelec-meson64`.

## 4. Implémentation

**Fichiers**
- Créer : `patches/kernel/meson64-vdec-7.0/NNNN-drm-cmdline-mode-interlace.patch`
  (le répertoire est déjà celui que `parts/modules.nix` passe en `extraPatches` ;
  le nom reste `meson64-vdec-7.0` même si le patch est DRM — le répertoire est
  l'unique série noyau de la famille, le renommer est un changement séparé).
- Aucune modification de `parts/modules.nix` : `patchNames` ramasse tout `*.patch`.

**Tâches**

1. Récupérer l'arbre noyau exact (`inputs.nixbian.legacyPackages.x86_64-linux.meson64.kernelSrcs.meson64-edge`,
   noyau 7.0) et localiser la boucle d'appariement de `drm_mode_parse_command_line_for_connector`.
2. Écrire le patch (variante 1), vérifier `git apply --check` sur l'arbre décompressé.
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
