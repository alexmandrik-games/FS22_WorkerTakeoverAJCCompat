# FS22_WorkerTakeoverAJCCompat

Compatibility bridge between [Worker Takeover](https://www.farming-simulator.com/mod.php?mod_id=300336&title=fs2022) and [Tool Height Control Additional Features](https://www.farming-simulator.com/mod.php?mod_id=254186) (`FS22_attacherJointControl`).

When you sit in the vehicle and dismiss an AI worker, Worker Takeover keeps implements lowered/on. The height-control addon still forces cutter headers to `upperAlpha` in `onAIImplementEnd`, so the table lifts. This mod keeps the sampled working height instead.

## Requires

- `FS22_WorkerTakeover`
- `FS22_attacherJointControl` (and its dependency `FS22_cutters_attacherJointControl`)

## Install

Zip the folder contents (flat: `modDesc.xml` at zip root) as `FS22_WorkerTakeoverAJCCompat.zip` into your FS22 `mods` folder, or use a GitHub Release asset.

## Releasing

Distribution zips are built by GitHub Actions — **no Lua minification** (readable scripts, same as ModHub practice).

1. Merge your changes to `main`.
2. Publish a GitHub Release with the desired version tag (a leading `v` is OK).
3. The [Release](.github/workflows/release.yml) workflow writes that version into `modDesc.xml` **inside the zip only**, then attaches `FS22_WorkerTakeoverAJCCompat.zip` (flat layout: `modDesc.xml` at zip root).

Manual dry-run: Actions → **Release** → Run workflow (optional version input; uploads a zip artifact only).
