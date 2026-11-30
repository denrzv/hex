# Hex builds for Ubuntu 22.04 LTS (x86_64)

These are unofficial builds of [Hex](https://github.com/anomalyco/hex) (local voice dictation and
meeting recording) for **Ubuntu 22.04 LTS on x86_64 (Intel/AMD)**.

Official Linux builds are compiled on Debian 12 and need glibc 2.36, so they don't start on
Ubuntu 22.04 (glibc 2.35). This repository runs upstream's own release pipeline
(`scripts/build-linux.sh` and `scripts/package-linux.sh`) inside an `ubuntu:22.04` Docker image on
GitHub's x86_64 runners, then publishes the result as a GitHub Release.

## Install on the laptop

```sh
# CPU check: the default build needs AVX2 (Intel Haswell / 4th-gen Core i7, 2013+)
grep -o -m1 avx2 /proc/cpuinfo || echo "no AVX2: use an *-ivybridge release"

gh release download -R denrzv/hex -p '*.deb'        # or download it from the Releases page
sudo apt install ./hex-*-linux-x64.deb wl-clipboard # wl-clipboard only matters on Wayland
hex model install
hex
```

Use the `.deb`. Hex never updates a package-managed install by itself, so it won't replace itself
with an official build that needs glibc 2.36. The bare `hex-<version>-linux-x64` executable is
included too.

## After installing: meeting recording needs a newer PipeWire

Meeting recording (Labs › Meetings) records your microphone through ALSA. It records the other
speakers (system audio) by running PipeWire's `pw-record` like this:

```
pw-record … -P '{ stream.capture.sink = true … target.object = "<sink>" }' -
```

Ubuntu 22.04 ships PipeWire **0.3.48**, which can't run that command:

| Hex needs | PipeWire 0.3.48 | Supported since |
|---|---|---|
| `pw-record -P/--properties` | missing: `pw-record` exits with "invalid option -- 'P'" | 0.3.52 |
| raw audio on stdout (`-`) | writes a WAV file instead | ~0.3.65 |
| `target.object` (pick an output) | ignored by 22.04's WirePlumber 0.4.8 | 0.3.64 era |

**Symptom:** a meeting recording contains only your own voice, even with "whole computer" selected.

Check:

```sh
pactl info | grep "Server Name"     # e.g. "PulseAudio (on PipeWire 0.3.48)"
pw-record --version
pw-record -P '{ stream.capture.sink = true }' /tmp/t.wav   # "invalid option" = too old
```

### Fix: upgrade PipeWire and WirePlumber, staying on Ubuntu 22.04

The community `pipewire-debian` PPA provides PipeWire 1.x built for 22.04 (jammy):

```sh
sudo add-apt-repository ppa:pipewire-debian/pipewire-upstream
sudo add-apt-repository ppa:pipewire-debian/wireplumber-upstream
sudo apt update

# Preview: the Remv lines should only be PipeWire / media-session packages
sudo apt full-upgrade --simulate | grep -E '^(Inst|Remv)'

sudo apt full-upgrade
sudo apt install wireplumber libspa-0.2-bluetooth
sudo apt remove pipewire-media-session   # only if installed; WirePlumber replaces it
reboot
```

`apt full-upgrade` does not move you to Ubuntu 24.04. It only installs packages from your `jammy`
sources and the PPAs, and only `do-release-upgrade` changes the Ubuntu version. To stop Ubuntu from
offering 24.04 at all:

```sh
sudo sed -i 's/^Prompt=.*/Prompt=never/' /etc/update-manager/release-upgrades
```

Verify after the reboot:

```sh
pw-record --version                          # 1.x
pactl info | grep "Server Name"              # "PulseAudio (on PipeWire 1.x.x)"
# Play something in the headphones for ~5 s, then Ctrl-C and listen:
pw-record -P '{ stream.capture.sink = true }' --target "$(pactl get-default-sink)" /tmp/sys.wav
paplay /tmp/sys.wav
```

To undo: `sudo apt install ppa-purge`, then
`sudo ppa-purge ppa:pipewire-debian/wireplumber-upstream` and
`sudo ppa-purge ppa:pipewire-debian/pipewire-upstream`.

### Tips

- With wireless headphones that have both a USB dongle and Bluetooth (for example Razer Barracuda),
  use the dongle for meetings. Over Bluetooth, the headset switches to low-quality hands-free audio
  while its microphone is in use.
- Hex records every hardware output, but it skips virtual sinks (EasyEffects, combine, loopback)
  and sink names containing spaces or quotes. Check where the call plays with `pactl list short sinks`.
- No rebuild is needed: Hex runs the system's `pw-record`, so upgrading PipeWire is enough.

## Automatic builds

Every day at 06:17 UTC the workflow looks up upstream's latest stable release (`vX.Y.Z`; the
`ios-beta-*` prereleases are ignored). If this repository has no `vX.Y.Z-ubuntu22.04` release
yet, it builds and publishes one. To be notified, **Watch → Custom → Releases** on this repository.

Update the laptop with:

```sh
gh release download <tag> -R denrzv/hex -p '*.deb' && sudo apt install ./hex-*-linux-x64.deb
```

GitHub turns off scheduled workflows after 60 days without activity in the repository (it emails a
warning first). If that happens, re-enable the workflow on the Actions tab.

## Build a version by hand

GitHub → **Actions** → **Build Hex for Ubuntu 22.04 (x86_64)** → **Run workflow**, or:

```sh
gh workflow run build-ubuntu2204.yml -R denrzv/hex                   # latest upstream release, if not built yet
gh workflow run build-ubuntu2204.yml -R denrzv/hex -f hex_ref=v3.5.2 # always builds (re-uploads if released)
```

- `hex_ref`: an upstream tag (`v3.5.2`) or branch (`dev`, which builds as `0.0.0-dev-<run>`).
  Leave it empty for the latest upstream release.
- `x86_baseline`: `v3` (AVX2, the default) or `ivybridge` for older CPUs without AVX2.

The workflow checks that the binary needs at most glibc 2.35, installs the `.deb` in a clean
`ubuntu:22.04` container, runs `hex --version`, and publishes the release
`v<version>-ubuntu22.04` with the executable, `.deb`, `.rpm`, and `SHA256SUMS`.

## Files

- `docker/ubuntu2204.Dockerfile`: the build image, adapted from upstream
  `packaging/linux/build.Dockerfile`, with GCC 12, newer CMake, Vulkan headers and `glslc` built
  from source, and Rust stable.
- `scripts/check-glibc.sh`: fails if the binary needs a newer glibc or libstdc++ than Ubuntu 22.04 has.
- `.github/workflows/build-ubuntu2204.yml`: build, check, package, smoke test, and release.
