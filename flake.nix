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
        tracyClient = pkgs.callPackage ./nix/tracy-client.nix {};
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
        packages.tracyClient = tracyClient;
        packages.default = pkgs.stdenv.mkDerivation {
          pname = "crux";
          version = "0.1";
          src = ./.;
          
          postPatch = ''
            substituteInPlace lib/tracy/bindings.odin \
              --replace-fail '"tracy.so"' '"system:TracyClient"'
          '';
          
          nativeBuildInputs = [ odin ];
          buildInputs = [ tracyClient pkgs.zlib ];
          
          installPhase = ''
            runHook preInstall
            install -Dm755 build/crux $out/bin/crux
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
