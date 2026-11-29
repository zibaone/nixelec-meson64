{
  config,
  lib,
  ...
}:

{
  imports = [
    # Hook de persistance de la charge utile vendor (`nixelec.bootloaderHook`,
    # défaut false). Il n'apparaît que sur les cartes qui portent la charge
    # utile épinglée de `n5-boot.nix` : c'est cette forme-là qu'il réécrit.
    ../image/n5-bootloader-hook.nix
  ];

  hardware.nixbian = {
    board = lib.mkDefault "aml-s9xx-box";
    kernelVendor = lib.mkDefault "edge";
  };

  hardware.deviceTree.name = lib.mkForce "amlogic/meson-gxl-s905x-p212.dtb";

  # LED de façade : bleue quand le système tourne, rouge sinon.
  #
  # Le DT p212 n'a aucun nœud `leds`, et le mainline ne pilote pas la broche :
  # elle reste en entrée, donc la LED reste rouge. Le vendor, lui, la forçait
  # deux fois — `board_init()` du U-Boot 2015.01 écrit
  # `PREG_PAD_GPIO0_O bit 24` (= GPIODV_24) en sortie à 1, et son noyau la
  # reprend via le nœud `/sysled` (`led_gpio = <&gpio GPIODV_24 ...>`, lu par
  # `drivers/amlogic/led/led_sys.c` qui la met aussi à 1 au probe). D'où la
  # régression : remplacer le BL33 a supprimé le seul des deux qui existait
  # encore sous NixOS. Le vendor écrit 1 = bleu ; remettre la broche à 0
  # rallume le rouge. Vérifié sur la carte : `gpio-73 … out hi` et LED bleue.
  #
  # L'overlay rend la LED au noyau (`/sys/class/leds/n5:blue:status`), ce qui
  # la fait passer au bleu à la fin du boot au lieu de dépendre d'un état de
  # broche laissé par le chargeur.
  hardware.deviceTree.filter = lib.mkDefault "meson-gxl-s905x-p212.dtb";
  hardware.deviceTree.overlays = [
    {
      name = "magicsee-n5-led";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        #include <dt-bindings/gpio/gpio.h>
        #include <dt-bindings/gpio/meson-gxl-gpio.h>

        / {
          /* Lu par NixOS (apply_overlays.py) pour décider si l'overlay
             s'applique à ce DT ; en mode plugin, le nœud racine de la source
             n'est pas fusionné dans la base. */
          compatible = "amlogic,p212";

          fragment@0 {
            target-path = "/";

            __overlay__ {
              leds {
                compatible = "gpio-leds";

                led-blue {
                  label = "n5:blue:status";
                  gpios = <&gpio GPIODV_24 GPIO_ACTIVE_HIGH>;
                  default-state = "on";
                };
              };
            };
          };
        };
      '';
    }
  ];

  # VPU stateless meson-amvdec : c'est une capacité de la carte, pas du
  # lecteur. Sans elle, DRMPRIME n'a pas de décodeur à sélectionner et Kodi
  # décode en CPU sans le dire.
  nixelec.vpu.enable = lib.mkDefault true;

  # Récepteur IR du SoC : le nœud `ir@c8100580` est déjà actif dans le DTB
  # p212. Le nom d'entrée est un fait de carte — `nixelec-common` s'en sert
  # pour la règle udev (siège/libinput) et la sélection du device.
  nixelec.ir.inputName = lib.mkDefault "meson-ir";

  boot.loader.grub.enable = lib.mkForce false;

  # L'amorçage n'est **pas** décidé ici : la même N5 peut être restée sur son
  # U-Boot vendor ou avoir reçu le BL33 mainline. C'est `nixelec.bootloader`
  # (`modules/family/meson64.nix`) qui porte ensemble extlinux, le montage de
  # `NIXOS_BOOT` sur `/boot` et la forme de la charge utile ; l'hôte qui désigne
  # son unité pose `nixelec.bootloader = "mainline"`, les autres gardent le
  # défaut `vendor` (voir `docs/specs/03-installateur-deux-schemas.md`).

  boot.kernelParams = lib.mkForce [
    "console=ttyAML0,115200n8"
    "cma=256M"
    # Sortie HDMI : mode préféré, jamais forcé (`D`). L'EDID d'un téléviseur
    # annonce du 4K que GXL ne compose pas ; panfrost/lima n'y sont pour rien.
    # Côté carte, parce que c'est un fait du boîtier (et non du lecteur).
    "video=HDMI-A-1:1920x1080@60"
  ];
}
