# openHAB Homebrew Tap

<img align="right" width="220" src="logo.svg" alt="Homebrewed openHAB logo" />

[![CI Build](https://github.com/openhab/homebrew-openhab/actions/workflows/build.yml/badge.svg)](https://github.com/openhab/homebrew-openhab/actions/workflows/build.yml)
[![EPL-2.0](https://img.shields.io/badge/license-EPL%202-green.svg)](https://opensource.org/licenses/EPL-2.0)

This repository provides Homebrew formulae to install openHAB with the [Homebrew Package Manager](https://brew.sh) on macOS (and Linux).

For information about the general openHAB package, please visit the [openhab-distro GitHub repo](https://github.com/openhab/openhab-distro).
For general information about openHAB, please visit the [openHAB homepage](https://www.openhab.org).

## Usage

### Installing openHAB

If you are on Linux, it is recommended to use the APT or RPM packages, as APT and RPM are way more sophisticated than our Homebrew formulae.

For macOS, refer to the [openHAB Documentation](https://www.openhab.org/docs/installation/macos.html#package-installation).

### Snapshot Builds

The `openhab-snapshot` formula provides the latest snapshot build of openHAB:

```shell
brew install openhab-snapshot
```

Snapshots contain the latest changes and are often unstable, so only use them for testing or development purposes.
As only the latest snapshot builds are available for download, run `brew update` if the download fails.

## Documentation

- [openHAB](https://www.openhab.org/docs)
- [openHAB macOS Installation](https://www.openhab.org/docs/installation/macos.html#package-installation)
- Homebrew: `brew help`, `man brew` or check [Homebrew's documentation](https://docs.brew.sh)
- Homebrew Formula: Check the [Homebrew Formula Cookbook](https://docs.brew.sh/Formula-Cookbook)
