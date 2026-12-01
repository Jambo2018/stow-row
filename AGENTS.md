# StowRow repository guidance

When a user-facing change affects a screen or workflow shown in the documentation, refresh the English and Simplified Chinese screenshots in the same change. Capture the current macOS UI in light and dark appearances using sample apps, with no personal data visible. Both READMEs and both product pages share the screenshots in `docs/assets/`. Check that the captions, alt text, image dimensions, and usage instructions match the current UI.

Use `Scripts/package-app.sh` to create distribution ZIPs. Name each ZIP `StowRow-v<CFBundleShortVersionString>-macos-arm64.zip` and generate `SHA256SUMS` from that exact filename.
