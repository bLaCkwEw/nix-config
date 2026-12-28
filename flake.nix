{
  description = "NixOS and Home Manager configuration for blackwew";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hunk = {
      url = "github:modem-dev/hunk";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      hunk,
      hex,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
        };
      };
    in
    {
      homeConfigurations."blackwew" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;

        modules = [
          hunk.homeManagerModules.default
          ./home.nix
        ];

        extraSpecialArgs = { inherit hex; };
      };

      homeConfigurations."gabriel" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;

        modules = [
          ./user-gabriel.nix
        ];
      };

      nixosConfigurations.tina = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./system/tina/configuration.nix
        ];
      };
    };
}
