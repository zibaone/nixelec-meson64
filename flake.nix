{
  description = "nixelec-meson64 — couche NixOS réutilisable pour Amlogic meson64 (GX/G12/SM1)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/c8885d2a398f53541d10ffc942829889bb43c941";

    flake-parts.url = "github:hercules-ci/flake-parts";

    nixelec-common = {
      url = "github:zibaone/nixelec-common";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    nixbian = {
      # Lignée alignée sur celle de HavenOS / nixelec-sunxi64 (modèle B :
      # nixbian n'exporte que le matériel Armbian vanilla ; les patchs VDEC
      # meson64 vivent dans `./patches/kernel/meson64-vdec-7.0` de cette couche).
      # `follows` garantit un seul nixpkgs et un seul nixbian par évaluation.
      url = "github:zibaone/nixbian/1f3dcbd15e3c5dc588720f84393fd1d2c9dd2d68";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    v4l2request = {
      url = "github:zibaone/nix-v4l2-request";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      imports = [
        ./parts/modules.nix
        ./parts/configurations.nix
        ./parts/packages.nix
        ./parts/devshells.nix
        ./parts/checks.nix
      ];
    };
}
