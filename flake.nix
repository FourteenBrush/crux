{
  description = "Crux minecraft server implementation";
  inputs = {
    self.submodules = true;
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        tracyProfiler = pkgs.tracy;
        
        odin = pkgs.odin.overrideAttrs (old: {
         version = "dev-2026-11--a1afc819e";
          src = pkgs.fetchFromGitHub {
            owner = "odin-lang";
            repo = "Odin";
            rev = "ce0970c30fec8d3135738494d260ff881314a529";
            hash = "sha256-g2ycxMKxqzfsXqYyimwnSxXl6KHLqRj8ICQ4Cz6/8PQ=";
          };
        });
      in
      {
        packages.default = pkgs.stdenv.mkDerivation {
          pname = "crux";
          version = "0.1";
          src = ./.;
          
          nativeBuildInputs = [ odin ];
          buildInputs = [ pkgs.zlib ];
          
          installPhase = ''
            runHook preInstall
            install -Dm755 build/crux $out/bin/crux
            install -Dm755 build/tracy.so $out/lib/tracy.so
            runHook postInstall
          '';
        };
        
        devShells.default = pkgs.mkShell {
          inputsFrom = [ self.packages.${system}.default ];
          packages = [ tracyProfiler pkgs.gnumake ];
        };
        
        # nix run
        apps.default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/crux";
        };
      }
    );
}
