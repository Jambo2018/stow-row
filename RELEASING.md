# StowRow release checklist

Use an Apple silicon Mac with Xcode 27. Use a test account for the hardware checks, not a session with managed icons.

1. Run `swift test --disable-xctest --configuration release`. The defaults test operates on a temporary domain only.
2. Build with `Scripts/build-app.sh release`. In the test account confirm the proposed folder, then try PasteNow, WPS Cloud Service, WeChat and Lark separately. For each, check the icon disappears, returns and opens the original menu. Leave one disabled app unassigned and verify it stays off. Assign another disabled app to Hidden and check that it follows expansion and collapse. Verify Always visible turns it on, Always hidden keeps it off on normal expansion, and quitting restores its initial setting.
3. Test single reveal, Option-click, a shortcut conflict, migration of saved layouts, icon brightness on app launch and quit, wake, and connecting a display while the panel is open. On a notched Mac check horizontal access to the last icon. Try a normal quit and an interrupted launch; reopen and check recovery before removing the test build.
4. Update both versions in Support/Info.plist. Run `Scripts/capture.sh` on the sample Mac when the UI changes. Check the screenshots and both product pages against the build.

## Packaging

`Scripts/package-app.sh release` produces an ad-hoc preview ZIP and SHA256SUMS. The tag workflow publishes these as prereleases. It requires the repository's master branch to allow the Actions bot to commit updated download links and Pages to build from master /docs. Never move a published tag.

For a signed distribution, use a Mac with the **personal** Developer ID Application certificate, private key and a notarytool profile already in Keychain. Check the identity is suitable for public distribution before signing. Set `STOWROW_SIGN_IDENTITY` to that certificate’s identity and `STOWROW_NOTARY_PROFILE` to the profile name in the local environment, then run the same packaging command. Do not put keys or passwords in the project. Both settings are required together. The script signs with hardened runtime, submits to Apple, staples and checks the ticket, then creates the final ZIP and its checksum.

Before distributing signed builds, set the Actions repository variable `STOWROW_SIGNED_RELEASES` to `true`. This disables automatic ad-hoc publication. Publish the local signed ZIP and matching SHA256SUMS on a new version tag, then run the release workflow manually on that tag if the first run occurred before upload. The workflow checks for the published assets and syncs the site without touching signing credentials. It does not sign or notarize on a hosted runner.

## Download metadata

For versioned tags the workflow uses the published checksum, not a local rebuild. It updates both product pages, both READMEs, docs/update.json and Casks/stowrow.rb together. Rerun the job on the same tag if the site update fails. To prepare the same changes locally, run `python3 Scripts/sync-release.py vX.Y.Z /path/to/published/SHA256SUMS`. Check the Pages build and test the public ZIP and tap before announcing the release.
