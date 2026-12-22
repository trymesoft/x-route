# Releasing XRoute

**English** · [简体中文](../zh-CN/releasing.md)

The [release workflow](../../.github/workflows/release.yml) runs on pushed tags beginning with `v`. A tag must match the display version and both changelogs must contain release entries. Branch and PR builds only run checks and test packaging.

## Prepare a release

1. Update the display version and increment the global build number in `Info.plist`. Omit a trailing zero patch number. Never reuse a published version or overwrite an asset.
2. Move shipped items from Unreleased into matching release sections in both changelogs. Use the actual release date. Keep the Unreleased headings and any pending items.
3. Update both README links to `https://github.com/trymesoft/x-route/releases/download/v<VERSION>/XRoute-<VERSION>-arm64.dmg`.
4. Run the [tests](development.md) on Apple silicon and inspect the bilingual notes and DMG. Supply a fresh second argument to the packaging script if an existing local file would conflict.

```sh
tag="v$(plutil -extract CFBundleShortVersionString raw Info.plist)"
./Tools/release-notes.sh "$tag"
./Tools/package.sh "$tag"
```

## Publish and verify

Confirm that main is clean, synchronized and at the intended release commit. Verify its GitHub signature and wait for CI to pass. Pushing this signed tag publishes a public release.

```sh
git tag -s "$tag" -m "XRoute ${tag#v}"
git verify-tag "$tag"
git push origin "refs/tags/$tag"
```

Check [Actions](https://github.com/trymesoft/x-route/actions/workflows/release.yml). Only the publishing job has write access. The app uses ad hoc signing without Developer ID or Apple notarization.

```sh
verify_dir=$(mktemp -d)
gh release download "$tag" --dir "$verify_dir" --pattern '*.dmg*'
(cd "$verify_dir" && shasum -a 256 -c ./*.sha256)
```

Verify both download links. If an upload fails, check for a draft or published release before retrying. Never move a published tag. Local files under `dist/` stay outside Git.

The [1.2–1.7.1 archive](https://github.com/trymesoft/x-route/releases/tag/archive-1.2-1.7.1) has the original installers and a changelog only. [1.8](https://github.com/trymesoft/x-route/releases/tag/v1.8) also preserves its original DMG. Both releases include a combined `SHA256SUMS` file.
