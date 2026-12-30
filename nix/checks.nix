# ==================================================================================================
# Catalog Integration Checks
# ==================================================================================================

{
  pkgs,
  inputs,
  self,
}:

let
  inherit (pkgs) lib;
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux system;

  # ------------------------------------------------------------------------------------------------
  # Packages and Overlay
  # ------------------------------------------------------------------------------------------------
  packages = self.packages.${system};
  upstreamPackages = {
    inherit (inputs.activity-report.packages.${system}) activity-report;
    inherit (inputs.agent-memory.packages.${system}) agent-memory;
    inherit (inputs.agent-project-move.packages.${system}) agent-project-move;
    oxide-code = inputs.oxide-code.packages.${system}.default;
    inherit (inputs.statusline.packages.${system}) statusline;
    inherit (inputs.wakatime-cli.packages.${system}) wakatime-cli;
  }
  // lib.optionalAttrs isDarwin {
    inherit (inputs.listenbrainz-scrobbler.packages.${system}) listenbrainz-scrobbler;
  };

  packagePaths = lib.mapAttrs (
    _: package: {
      inherit (package) drvPath outPath;
    }
  );

  crossTarget =
    packageSet:
    if system == "aarch64-linux" then
      packageSet.pkgsCross.gnu64
    else
      packageSet.pkgsCross.aarch64-multiplatform;

  crossPackagePaths =
    packageSet:
    packagePaths {
      inherit ((crossTarget packageSet).pkgsStatic) hello;
    };

  overlay = pkgs.extend self.overlays.default;

  # ------------------------------------------------------------------------------------------------
  # Home Manager Evaluation
  # ------------------------------------------------------------------------------------------------
  username = "catalog-test";

  moduleNames = [
    "activity-report"
    "agent-project-move"
    "oxide-code"
    "statusline"
  ]
  ++ lib.optional isDarwin "listenbrainz-scrobbler";

  # oxide-code's Home Manager module wraps the locked ox package into finalPackage.
  directPackageModules = lib.remove "oxide-code" moduleNames;

  homeFixture = skills: {
    home = {
      inherit username;
      homeDirectory = if isDarwin then "/Users/${username}" else "/home/${username}";
      stateVersion = "26.11";
      file = lib.mapAttrs' (
        name: source: lib.nameValuePair ".agents/skills/${name}" { inherit source; }
      ) skills;
    };

    programs = {
      activity-report = {
        enable = true;
        settings = {
          labels.default = [ "work" ];
        };
      };

      agent-project-move.enable = true;

      oxide-code = {
        enable = true;
        settings.theme = "material-dark";
      };

      statusline.enable = true;
    };

    services = lib.optionalAttrs isDarwin {
      listenbrainz-scrobbler.enable = true;
    };
  };

  evalHome =
    packageSet: modules: skills:
    (inputs.home-manager.lib.homeManagerConfiguration {
      modules = modules ++ [
        (homeFixture skills)
      ];
      # Reconstructing either Nushell package with the host's zstd must change its derivation.
      pkgs = packageSet.extend (_: prev: { zstd = prev.hello; });
    }).config;

  snapshot = config: {
    packages = map (package: package.drvPath) config.home.packages;
    files = lib.mapAttrs (_: file: {
      source = toString file.source;
      inherit (file) text;
    }) config.home.file;
    launchd = lib.optionalAttrs isDarwin config.launchd.agents;
  };

  catalog = evalHome overlay (map (
    name: self.homeManagerModules.${name}
  ) moduleNames) self.lib.skills;
  upstream = evalHome pkgs (map (
    name: inputs.${name}.homeManagerModules.default
  ) moduleNames) inputs.plugins.lib.skills;

  installed = map (package: package.drvPath) catalog.home.packages;
  oxideCode = catalog.programs.oxide-code;
  skillSource = name: toString catalog.home.file.".agents/skills/${name}".source;
in
{
  # ------------------------------------------------------------------------------------------------
  # Overlay Check
  # ------------------------------------------------------------------------------------------------
  overlay =
    assert lib.assertMsg (
      packagePaths packages == packagePaths upstreamPackages
    ) "catalog package identity differs from upstream";
    assert lib.assertMsg (
      packagePaths (builtins.intersectAttrs packages overlay) == packagePaths upstreamPackages
    ) "catalog overlay package identity differs from upstream";
    assert lib.assertMsg (
      self.overlays.default null pkgs.pkgsStatic == { }
    ) "catalog overlay modified pkgsStatic";
    assert lib.assertMsg (
      lib.optionalAttrs isLinux (self.overlays.default null pkgs.pkgsMusl) == { }
    ) "catalog overlay modified pkgsMusl";
    assert lib.assertMsg (
      self.overlays.default null (crossTarget pkgs) == { }
    ) "catalog overlay modified pkgsCross";
    assert lib.assertMsg (
      crossPackagePaths overlay == crossPackagePaths pkgs
    ) "catalog overlay cross-package identity differs from nixpkgs";
    pkgs.emptyFile;

  # ------------------------------------------------------------------------------------------------
  # Home Manager Check
  # ------------------------------------------------------------------------------------------------
  home-manager =
    assert lib.assertMsg (
      snapshot catalog == snapshot upstream
    ) "catalog Home Manager configuration differs from direct upstream imports";
    assert lib.assertMsg (
      lib.all (name: builtins.elem upstreamPackages.${name}.drvPath installed) directPackageModules
      && oxideCode.package.drvPath == inputs.oxide-code.packages.${system}.ox.drvPath
      && builtins.elem oxideCode.finalPackage.drvPath installed
    ) "Home Manager defaults did not install the locked upstream packages";
    assert lib.assertMsg (
      lib.all (name: skillSource name == "${upstreamPackages.${name}}/share/skills/${name}") [
        "activity-report"
        "agent-project-move"
      ]
      && lib.all (name: skillSource name == toString inputs.plugins.lib.skills.${name}) (
        builtins.attrNames inputs.plugins.lib.skills
      )
    ) "Home Manager skill links differ from their upstream sources";
    pkgs.emptyFile;
}
