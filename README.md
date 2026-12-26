# Collie Mac packages

**Want Collie on your Mac?** The installer isn't ready yet; it is being ported in [collielinux/collie-silicon-installer](https://github.com/collielinux/collie-silicon-installer). This repository holds the packages it will install. It is not an installer, and it is not a copy of Collie.

This is the home of the Apple Silicon add-on packages for [Collie](https://github.com/collielinux/collie), the tooling that releases and qualifies them, and the Mac manual. The desktop on a Mac is Collie's own; these packages add what the hardware needs on top of it.

## Packages

| Package | What it does | Version |
| --- | --- | --- |
| [`collie-mac`](collie-mac/) | Apple Silicon defaults and support services: the Wi-Fi backend and resume recovery, microphone mapping, speaker safety, the notch, the keyboard, battery charge limits and hardware video decode | Semver, in `collie-mac/version` |
| [`collie-mac-boot`](collie-mac-boot/) | Boot support: the initramfs and vendor firmware, in-place encryption, first boot, Limine and U-Boot, update verification and factory reset | The UTC date of the commit its recipe pins |

Both are built by recipes in [collielinux/collie-pkgs](https://github.com/collielinux/collie-pkgs) for aarch64. Each recipe pins an exact commit of this repository.

## What else is here

- [`mac-manual/`](mac-manual/): Omarchy's user manual for a Mac, not ported yet, covering only what differs from [Omarchy's manual](https://omarchy.org/manual/).
- [`tools/`](tools/): release orchestration, VM and hardware acceptance, evidence checks and package resolution.
- [`test/integration/`](test/integration/): tests of the packages together, and against the Collie runtime they install into.

## The package contract

Every top-level package directory has:

- `install DESTDIR`, which stages the package into an absolute root and enables or starts nothing.
- `test/all`, which runs the package's own tests from a copy of the directory alone.
- `README.md` and `LICENSE`.
- A version: a `version` file, or one its recipe derives from the source.

A package never reads another package's tree or the runtime's source. Tests that need the runtime take a checkout of it from `COLLIE_TEST_RUNTIME` and skip without one.

## Running the tests

```bash
collie-mac/test/all
collie-mac-boot/test/all
COLLIE_TEST_RUNTIME=~/code/collie test/integration/all
```

CI runs all of them, with the runtime pinned to a reviewed commit.

## Contributing

Package changes come here, to [collielinux/collie-silicon-pkgs](https://github.com/collielinux/collie-silicon-pkgs), as pull requests against `main`. The rule of thumb: if a change only means something on an Apple Silicon Mac, it belongs in a package here; if Collie needs a new place for a platform to plug in, or the fix helps other machines too, it belongs upstream in [collielinux/collie](https://github.com/collielinux/collie). Installer and packaging changes have homes of their own. [CONTRIBUTING.md](CONTRIBUTING.md) explains each, with examples.

## Where this comes from

This is a fork of Omarchy's [omacom/omarchy-mac-pkgs](https://github.com/omacom/omarchy-mac-pkgs), ported to Collie and Niri. Issue numbers in the code and docs are Omarchy's. `mac-manual/` and `tools/` have not been ported yet: they still describe Omarchy and hold its release records.

## Credits

Omarchy Mac was started by [Naeem Malik](https://github.com/malik-na) in September 2025, when he first brought Omarchy to Apple Silicon Macs, and it grew from there into the community project these packages come from. Thanks to everyone who has contributed since, to Asahi Linux and Asahi Alarm for making Linux on Apple Silicon possible, and to DHH for creating Omarchy.

## License

MIT, as Collie. See [LICENSE](LICENSE).
