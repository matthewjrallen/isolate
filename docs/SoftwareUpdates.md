# Software update releases

Isolate uses the official Sparkle 2.10.1 Swift package. The app checks a signed HTTPS appcast and requires the EdDSA signature of the ZIP before extraction. Release notes are embedded in the signed feed and signature failures have no expiration. The Sparkle framework, updater, installer and XPC services are embedded in both Mac architecture slices. [Sparkle security settings](https://sparkle-project.org/documentation/customization/)

## Configure downloads

The public `matthewjrallen/isolate` repository hosts both the release downloads and the signed appcast. The app fetches `https://raw.githubusercontent.com/matthewjrallen/isolate/stable/appcast.xml` and downloads the update ZIP from the matching GitHub release without signing in. Keep this feed URL available to installed copies after shipping.

On the first successful publication, the release workflow creates the feed-only `stable` branch with the signed appcast, after the downloads have been verified. The publish job uses the repository’s built-in `GITHUB_TOKEN` with `contents: write`. Configure `SPARKLE_PRIVATE_KEY` as described below before pushing the first Sparkle-enabled release tag. [GitHub Actions token permissions](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions)

## Signing key and Actions secret

The production Keychain account is `com.isolate.macos`. Use the pinned official tools from the repository checkout. The public lookup gives the value expected in `SUPublicEDKey` and never exports the private seed.

```sh
tools="$(./Scripts/sparkle-tools.sh)"
"$tools/bin/generate_keys" --account com.isolate.macos -p
```

Only if Sparkle reports that the account has no key, and generation has been approved, run `"$tools/bin/generate_keys" --account com.isolate.macos` **once**. Embed the public value in `Resources/Info.plist`. Losing the private seed breaks future signed ZIP updates for installed copies. Keep a backup on an encrypted offline volume or in an encrypted password vault. Sparkle’s `generate_keys --account com.isolate.macos -x /path/on/encrypted/volume/isolate.key` exports it after approval. Restore it with `generate_keys --account com.isolate.macos -f /path/on/encrypted/volume/isolate.key`. [Sparkle key management](https://sparkle-project.org/documentation/#security)

After approval to export the seed and configure the GitHub secret, make a temporary protected export outside the project. Keep shell tracing disabled. With authenticated GitHub CLI, provide the export to the secret command through standard input.

```sh
umask 077
isolate_key_dir="$(mktemp -d "${TMPDIR:-/tmp}/isolate-key.XXXXXXXX")"
"$tools/bin/generate_keys" --account com.isolate.macos -x "$isolate_key_dir/key"
gh secret set SPARKLE_PRIVATE_KEY --repo matthewjrallen/isolate < "$isolate_key_dir/key"
rm "$isolate_key_dir/key"
rmdir "$isolate_key_dir"
```

Without GitHub CLI, open **Settings → Secrets and variables → Actions → New repository secret** in `matthewjrallen/isolate`. Enter `SPARKLE_PRIVATE_KEY` as the name, use `pbcopy < "$isolate_key_dir/key"` to copy the seed to the clipboard for the **Secret** field, save the secret, and clear the clipboard with `pbcopy </dev/null`. Avoid clipboard history while transferring the seed. Remove the protected export and directory after the transfer. [GitHub Actions secrets](https://docs.github.com/en/actions/security-for-github-actions/security-guides/using-secrets-in-github-actions)

The workflow supplies the seed to Sparkle’s utilities on standard input with `--ed-key-file -`. It checks the archive signature against the public key embedded in the ZIP and validates the signed feed using Sparkle. Only the tag-triggered publication job receives signing secrets. Keep the public key constant across updates, and restrict who can push release tags to the source repository.

## Publish and recover

Run the local tests and packaging command from the [README](../README.md#packaging-and-publishing) and update the version, build number and notes. Each build number and stable version must be higher than the newest feed entry. With publication approved, push the `v` tag for the exact commit. The release workflow builds once, preserves that package as a workflow artifact, stages and publishes the GitHub release, verifies public asset bytes and publishes the signed feed last. The feed keeps the latest five stable entries and GitHub keeps the corresponding versioned downloads. ZIPs are full updates. DMGs are for manual installation.

If publication fails, check the Actions run and fix the reported precondition. Use **Re-run failed jobs** to reuse the validated package artifact. The publisher verifies existing published releases against that package and refuses to replace their assets. If the feed advanced while an older run was pending, keep the newer feed. A failed signature or missing asset leaves the existing feed in place.

If Gatekeeper or the app’s installation location prevents an update, use the official DMG to replace the app in a writable Applications folder. Ad hoc signing can invalidate Accessibility authorisation or a login-item registration when the binary changes. Reopen **Settings → Permissions** or **General** to recover. Developer ID signing and notarisation can be added later around the existing inside-out signing step. Keep the same EdDSA seed during that transition and notarise and staple the app before archiving. [Sparkle key rotation and distribution](https://sparkle-project.org/documentation/)

## Test an update safely

Use a separate Keychain account named `com.isolate.macos.update-test`. Look up its public key with `"$tools/bin/generate_keys" --account com.isolate.macos.update-test -p`. Generate it only once, with approval, if it is absent. Then run the local fixture test after building the release bundle.

```sh
./Scripts/release.sh
./Scripts/test-update.sh
```

The fixture copies the app under a temporary bundle identifier, makes a newer build, and uses a signed feed on `127.0.0.1`. It verifies update detection and embedded notes, rejection of a modified ZIP, installation and relaunch, saved preferences, the current-version result, and failure when the feed goes offline. Loopback HTTP allowances exist only in those temporary bundles. The fixture leaves the stable feed and production Keychain account alone. It exercises Sparkle through its supported test user driver. To verify the native UI as well, use **Check for Updates…** against a signed test feed and check release notes, progress, defer and skip. With permission granted to a test copy, verify restoration with active isolation and with deliberately revoked access before accepting an update. Check browser download Gatekeeper behaviour, login-item persistence and Intel startup on representative Macs.
