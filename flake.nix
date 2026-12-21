# ==================================================================================================
# flake-catalog
# ==================================================================================================

{
  description = "Versioned Nix flake catalog for Hakula's projects";

  nixConfig = {
    extra-substituters = [ "https://cache.hakula.xyz" ];
    extra-trusted-public-keys = [
      "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0="
    ];
  };

  # ------------------------------------------------------------------------------------------------
  # Inputs
  # ------------------------------------------------------------------------------------------------
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    devkit = {
      url = "github:hakulab/devkit/v11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    activity-report.url = "github:hakulab/activity-report/v0.3.0";
    agent-memory.url = "github:hakulab/agent-memory/v0.1.0-rc.1";
    agent-project-move.url = "github:hakulab/agent-project-move/v0.6.0";
    listenbrainz-scrobbler.url = "github:hakulab/listenbrainz-scrobbler/v0.5.0";

    oxide-code = {
      url = "github:hakulab/oxide-code/v0.2.0-rc.3";
      inputs.agent-memory.follows = "agent-memory";
    };

    plugins.url = "github:hakulab/plugins";
    statusline.url = "github:hakulab/statusline/v2.0.0";
    wakatime-cli.url = "github:hakulab/wakatime-cli/v2.28.4-hakula.5";
  };

  # ------------------------------------------------------------------------------------------------
  # Outputs
  # ------------------------------------------------------------------------------------------------
  outputs =
    {
      self,
      nixpkgs,
      devkit,
      activity-report,
      agent-memory,
      agent-project-move,
      listenbrainz-scrobbler,
      oxide-code,
      plugins,
      statusline,
      wakatime-cli,
      ...
    }@inputs:
    {
      homeManagerModules = {
        activity-report = activity-report.homeManagerModules.default;
        agent-project-move = agent-project-move.homeManagerModules.default;
        listenbrainz-scrobbler = listenbrainz-scrobbler.homeManagerModules.default;
        oxide-code = oxide-code.homeManagerModules.default;
        statusline = statusline.homeManagerModules.default;
      };

      lib.skills = plugins.lib.skills;

      overlays.default =
        _: prev:
        nixpkgs.lib.optionalAttrs (
          prev.stdenv.buildPlatform == prev.stdenv.hostPlatform
          && prev.stdenv.hostPlatform == prev.stdenv.targetPlatform
          && !(prev.stdenv.hostPlatform.isStatic or false)
          && !(prev.stdenv.hostPlatform.isMusl or false)
        ) (self.packages.${prev.stdenv.hostPlatform.system} or { });
    }
    // devkit.lib.eachSystem devkit.lib.systems (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        dk = devkit.lib.mkLib pkgs;

        preCommit = dk.preCommit {
          src = ./.;
          hooks = {
            markdownlint-cli2.settings.configPath = "";
            prettier.enable = true;
            shellcheck.enable = true;
            shfmt.enable = true;
          };
        };
      in
      {
        # ------------------------------------------------------------------------------------------
        # Dev Shell
        # ------------------------------------------------------------------------------------------
        devShells.default = pkgs.mkShell {
          name = "flake-catalog-dev";
          inputsFrom = [ preCommit ];
        };

        # ------------------------------------------------------------------------------------------
        # Packages
        # ------------------------------------------------------------------------------------------
        packages = {
          activity-report = activity-report.packages.${system}.activity-report;
          agent-memory = agent-memory.packages.${system}.agent-memory;
          agent-project-move = agent-project-move.packages.${system}.agent-project-move;
          oxide-code = oxide-code.packages.${system}.default;
          statusline = statusline.packages.${system}.statusline;
          wakatime-cli = wakatime-cli.packages.${system}.wakatime-cli;
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          listenbrainz-scrobbler = listenbrainz-scrobbler.packages.${system}.listenbrainz-scrobbler;
        };

        # ------------------------------------------------------------------------------------------
        # Checks
        # ------------------------------------------------------------------------------------------
        checks = self.packages.${system} // import ./nix/checks.nix { inherit pkgs inputs self; };

        # ------------------------------------------------------------------------------------------
        # Formatter
        # ------------------------------------------------------------------------------------------
        formatter = pkgs.nixfmt-tree;
      }
    );
}
