# Third-party notices

See the [dependency versions, declared licenses and bundled texts](priv/static/licenses/dependencies.txt) and [CycloneDX inventory](priv/static/licenses/sbom.cdx.json). On a running server use `/licenses/dependencies.txt` and `/licenses/sbom.cdx.json`.

## Nunito

Copyright 2014 The Nunito Project Authors (https://github.com/googlefonts/nunito). Distributed under the [SIL Open Font License 1.1](priv/static/fonts/Nunito-OFL.txt). Include the [native copy](ios/KuToDo/Fonts/Nunito-OFL.txt) with the iOS font. Both TTF copies have SHA-256 `bb55a5ca5c2042335b3991af27c4d0705d0ef41cac6164ac737fd8f2a1e85207`. Confirm the upstream revision, embedded version, modifications and reserved names before redistribution. Verify the text and font in the built app and web release.

## Shared Apache License 2.0

For entries marked `shared text`, see `deps/cc_precompiler/LICENSE` inside the dependency report. Six locked Hex packages declare Apache-2.0 but omit a standalone license file. The report includes the license sections from the packaged READMEs for db_connection 2.10.3, ecto 3.15.0, ecto_sql 3.15.0, elixir_make 0.10.1 and postgrex 0.23.1. For elixir_make, the README refers to Elixir and the versioned Hex metadata specifies Apache-2.0. For file_system 1.1.1, see the [tagged license](https://github.com/falood/file_system/blob/v1.1.1/LICENSE).

Recheck the release notices before updating the version-specific entries in `scripts/inventory.exs`. Verify the complete shared text before changing its SHA-256.

## Reproduction and limits

After staging asset changes, run:

```sh
mix deps.get --check-locked
elixir scripts/inventory.exs
git diff -- priv/static/licenses
elixir scripts/inventory.exs --check
```

Review every changed license, notice and checksum. The inventory covers locked Hex packages including build tools and tracked PNG, SVG, ICO, TTF and JS files in the client asset trees. The package metadata is a declaration, not a compatibility determination. The report includes nested license files such as Snabbdom’s MIT license in Hologram and the Argon2 reference header, with trailing whitespace normalized. Resolve each `upstream review required` entry against its exact release and check embedded notices in vendored C and browser code.

Before shipping, separately scan built JS/CSS, native archives, runtime and OS packages, the final container and downloaded build tools including Tailwind and esbuild. Record component licenses, modifications, source obligations and artifact hashes. Include applicable notices in each artifact and retain the reviewed SBOM with the release.
