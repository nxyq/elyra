# Elyra (nya.elyra.ps)

## Build
1. `brew install xcodegen`, then `./setup.sh` and `xcodegen` (generates Elyra.xcodeproj).
2. Run `./setup.sh` (clones zsign), then `xcodegen`. OpenSSL is pulled in via Swift Package Manager.
3. Set your team in Signing & Capabilities, run on device (iOS 16+; Liquid Glass on iOS 26+).

## Features
Import IPAs (Files), import certs (.p12 + .mobileprovision, password verified, stored in Keychain),
edit bundle ID / name / version, sign, export via share sheet, AltStore-style sources with search & download.

## Install (for users)
1. Download `Elyra-unsigned.ipa` from the latest GitHub Release.
2. Sign and install it with any external signer (ESign, Feather, zsign, …).
3. Open Elyra → Certificates → **+** and import your own `.p12` and `.mobileprovision` (enter the password).
4. Import or download IPAs, pick your certificate, sign, and export.

## Publishing a release (maintainers)
`git tag v1.0 && git push --tags` — the workflow builds the IPA and attaches it to a GitHub Release.
