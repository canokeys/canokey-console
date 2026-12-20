# CanoKey Console

CanoKey Console manages your CanoKey over USB or NFC. Use it to manage OATH one-time codes, FIDO passkeys, PIV and OpenPGP keys, and device settings.

## Install

[CanoKey Console 1.3.7](https://github.com/canokeys/canokey-console/releases/tag/v1.3.7) is available on GitHub. It includes Windows and macOS archives and Linux Snap, Flatpak, and AppImage packages.

| Platform | Where to get Console |
| --- | --- |
| Web | [CanoKey Console Web](https://console.canokeys.org) in Chrome or another browser with WebUSB |
| Android | [Google Play](https://play.google.com/store/apps/details?id=org.canokeys.console) |
| iPhone and iPad | [App Store](https://apps.apple.com/app/canokey-console/id6476454147) |
| Windows | [GitHub Releases](https://github.com/canokeys/canokey-console/releases/latest) |
| macOS | [Homebrew](https://github.com/canokeys/homebrew-tap) |
| Linux | [Snap Store](https://snapcraft.io/canokey-console) or [GitHub Releases](https://github.com/canokeys/canokey-console/releases) for Flatpak and AppImage |

On **Windows**, extract the entire ZIP and run `canokey-console.exe`. Keep the DLLs and `data` folder alongside it.

On **macOS**, install with Homebrew. Console supports macOS 12 and later on Intel and Apple Silicon.

```sh
brew install --cask canokeys/tap/canokey-console
```

On **Linux**, connect the Snap’s PC/SC interface to use CanoKey over USB. The Snap is available for AMD64 and ARM64.

```sh
sudo snap install canokey-console
sudo snap connect canokey-console:pcscd
snap run canokey-console
```

For releases with Linux packages, download the `.flatpak` or `.AppImage` for
your architecture (`x86_64` or `aarch64`). Both use the host's PC/SC service
(`pcscd`) and CCID driver to access a CanoKey over USB.

For **Flatpak**, install and run it from the download directory.

```sh
flatpak install --user ./canokey-console-*.flatpak
flatpak run org.canokeys.console
```

The **AppImage** is built on Ubuntu 24.04 and needs GTK 3 and the host's graphics libraries,
including `libgles2` on Ubuntu.
USB access also needs the host's PC/SC client library.

```sh
chmod +x ./canokey-console-*.AppImage
./canokey-console-*.AppImage
```

On systems without FUSE, launch it with `--appimage-extract-and-run`.

## Use your CanoKey

Console adjusts the available settings to the connected [CanoKey model](docs/device-capabilities.md) and firmware. Dev and Nano use USB, Air uses NFC, and Canary supports both. On Air you can calculate OTPs in Console, but USB keyboard output and Pass are unavailable.

- To read a CanoKey over NFC, open the applet you want to use. Start a scan when prompted and hold the key near your phone until reading finishes.
- To use an external NFC reader in the native app, connect it and open **Connection** at the bottom of the sidebar or navigation drawer. Select the contactless slot (often named **PICC**), grant USB access if asked, and leave your CanoKey on the reader during the operation. The app remembers the reader and pauses built-in NFC and direct USB connections until you select **Automatic**.
- To use CanoKey to sign in to a Mac and unlock its login keychain, follow the [macOS login guide](docs/piv-macos-login.md).

## Troubleshooting

Open **Settings > View Logs** to inspect or copy recent diagnostic messages. The app keeps up to 500 entries in memory for the current session. You can pause recording from the same screen.

APDU logs include command headers, lengths, applet IDs, status words, timing, and recognized public data such as firmware versions and settings. The app masks PINs, keys, credential data, NDEF messages, and unrecognized payloads before logging them. Logs can still include device serial numbers and reader names. Review copied logs before sharing them.

For more help, see the [CanoKey documentation](https://docs.canokeys.org) or open an issue on [GitHub](https://github.com/canokeys/canokey-console/issues).

## License

CanoKey Console is distributed under the [MIT License](LICENSE).
