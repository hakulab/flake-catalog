# flake-catalog

[![CI](https://github.com/hakulab/flake-catalog/actions/workflows/ci.yml/badge.svg)](https://github.com/hakulab/flake-catalog/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Versioned Nix flake catalog for Hakula's projects. Packages are the upstream derivations, with each project's locked dependencies and toolchain preserved.

## Outputs

Packages use `packages.<system>.<name>`. Original Home Manager modules use `homeManagerModules.<name>`.

| Name                                               | aarch64-darwin | aarch64-linux | x86_64-linux | Home Manager |
| -------------------------------------------------- | -------------- | ------------- | ------------ | ------------ |
| [`activity-report`][activity-report]               | Yes            | Yes           | Yes          | Yes          |
| [`agent-memory`][agent-memory]                     | Yes            | Yes           | Yes          |              |
| [`agent-project-move`][agent-project-move]         | Yes            | Yes           | Yes          | Yes          |
| [`listenbrainz-scrobbler`][listenbrainz-scrobbler] | Yes            |               |              | Darwin       |
| [`oxide-code`][oxide-code]                         | Yes            | Yes           | Yes          | Yes          |
| [`statusline`][statusline]                         | Yes            | Yes           | Yes          | Yes          |
| [`wakatime-cli`][wakatime-cli]                     | Yes            | Yes           | Yes          |              |

`lib.skills` exposes [Plugins](https://github.com/hakulab/plugins)' skill sources. `overlays.default` aliases those packages in the consumer's package set.

## Consume

Add the input and commit the resulting lock:

```nix
# Stable channel (pinned release tag)
inputs.flake-catalog.url = "github:hakulab/flake-catalog/<tag>";

# Unstable channel (floating main)
inputs.flake-catalog.url = "github:hakulab/flake-catalog";
```

Release tags (such as `v0.2.0`) act as stable pinned snapshots locking a verified set of upstream revisions. Floating `main` acts as the unstable channel tracking the latest verified updates.

Keep the catalog's project inputs and transitive dependencies unchanged, without consumer `follows` overrides. Overriding them changes the tested derivations.

Select packages directly:

```nix
environment.systemPackages = [
  inputs.flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.wakatime-cli
];
```

Each Home Manager module selects its locked upstream package by default on supported native platforms.

```nix
imports = [ inputs.flake-catalog.homeManagerModules.activity-report ];
programs.activity-report.enable = true;
```

To access catalog packages through `pkgs`, add `inputs.flake-catalog.overlays.default` to `nixpkgs.overlays` and select `pkgs.activity-report`. Install individual skill sources through `home.file`:

```nix
home.file.".agents/skills/review".source = inputs.flake-catalog.lib.skills.review;
```

## Cache

Input flakes' `nixConfig` is not inherited. Configure the cache in your root flake:

```nix
nixConfig = {
  extra-substituters = [ "https://cache.hakula.xyz" ];
  extra-trusted-public-keys = [
    "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0="
  ];
};
```

For NixOS / nix-darwin, put the same settings under `nix.settings`, following the host's trust policy.

## Versioning

Release tags are cut from `main` after CI passes. Catalog versions are independent of project versions. Removing or renaming an output or dropping a platform requires a major version. Additions are minor, and compatible corrections and project updates are patch changes unless an integration contract changes.

## Development

```bash
nix develop
run-hooks
nix flake check --all-systems
```

See devkit's shared [CI](https://github.com/hakulab/devkit/blob/v11/docs/ci.md) and [release procedures](https://github.com/hakulab/devkit/blob/v11/docs/releasing.md).

## License

Copyright (c) 2026 [Hakula](https://hakula.xyz). Licensed under the [MIT License](LICENSE).

[activity-report]: https://github.com/hakulab/activity-report
[agent-memory]: https://github.com/hakulab/agent-memory
[agent-project-move]: https://github.com/hakulab/agent-project-move
[listenbrainz-scrobbler]: https://github.com/hakulab/listenbrainz-scrobbler
[oxide-code]: https://github.com/hakulab/oxide-code
[statusline]: https://github.com/hakulab/statusline
[wakatime-cli]: https://github.com/hakulab/wakatime-cli
