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

## Recommended Labs features

Labs features are experimental and off by default. Turn them on in **Settings → Labs** or from a
terminal:

```sh
hex labs list            # what's available on this machine
hex labs on <name>
hex labs off <name>
```

This list is based on Hex 3.5.2 on Linux. Names can change between versions, so check
`hex labs list` after updating.

### Meetings

| Name | What it does |
|---|---|
| `live-chapters` | Splits the meeting transcript into chapters while it records |
| `transcript-edits` | Select and delete lines in a saved transcript; summaries and exports use what's left |
| `stop-any-call-recording` | Stops a recording 30 s after the call app releases the microphone |
| `meeting-audio-source` | Records one app or one output device instead of all computer audio (keeps notifications and music out) |
| `drop-transcribe` | Drop an audio/video file (MP4, MKV, WebM, MP3, M4A, …) on the Hex window to get a transcript next to it |
| `keep-recordings` | Keeps dictation audio in History, so it can be transcribed again with another model |

### Dictation

| Name | What it does |
|---|---|
| `live-text` | Shows your words beside the recording indicator while you speak |
| `failure-notices` | Shows why a dictation failed instead of silently doing nothing |
| `filler-words` | Removes "um" and "uh" without an AI model |
| `spoken-formatting` | "new line", "new paragraph", "open/close quote" become line breaks and quotes |
| `spoken-symbols` | "comma", "colon", "underscore", "hashtag" become symbols |
| `stop-phrase` | Say a phrase to finish a hands-free dictation; the phrase isn't pasted |
| `vocabulary-files` | Import and export custom vocabulary (names, project terms) as CSV |
| `dictation-style` | Writes each dictation as Polished, Casual, Notes, or Verbatim |

### Other

| Name | What it does |
|---|---|
| `terminal-paste-shortcut` | A second dictation shortcut that always pastes with Ctrl+Shift+V (for terminals) |
| `typed-text` | Runs Hex's cleanup on text already typed in the focused field and replaces it |
| `skip-pauses` | Shortens long pauses before transcribing, so text pastes sooner on laptops without a strong GPU |
| `unload-idle` | Frees the speech model's memory after a period of no use |
| `confirm-long-cancels` | After 10 s of recording, cancelling needs a second press |
| `history-stats` | Dictation statistics: time saved, most active hours, a heatmap |

### X11 or Wayland

Check your session with `echo $XDG_SESSION_TYPE`.

- **X11:** everything above works. Skip `gnome-meeting-capsules`, `gnome-annotate`, and
  `gnome-clipboard-restore`, because X11 shows overlays and restores the clipboard without them.
  `live-typing` isn't available on X11.
- **GNOME on Wayland:** also turn on `gnome-meeting-capsules` (the meeting offer and recording
  indicator float over the call), `gnome-annotate`, and `gnome-clipboard-restore`. They need
  XWayland to be running. `live-typing` types your words into the text box as you speak.

### Starter set

```sh
hex labs on live-chapters
hex labs on stop-any-call-recording
hex labs on drop-transcribe
hex labs on live-text
hex labs on filler-words
hex labs on failure-notices
```

## Local AI model for meeting summaries and live chapters (not yet tried)

Meeting titles, summaries, and the `live-chapters` Lab need an AI model. On Linux, Hex sends the
transcript to **OpenCode**, which forwards it to the model you configure. That model can run
locally, so nothing leaves the laptop.

### What Hex asks of the model (from the Hex 3.5.2 source)

| Feature | Text per request | Time limit | Returns |
|---|---|---|---|
| Live chapters (every ~3 min of meeting) | ≤ 3,600 chars (~1k tokens) | **20 s** | 2–5 word chapter name, JSON |
| Chapter boundary refining (after the meeting) | small excerpt | 30 s per call | line numbers, JSON |
| Title | ≤ 5,000 chars (~1.5k tokens) | 30 s | `{"title": …}` |
| Summary | ≤ 12,000 chars (~3–4k tokens) | **60 s per call, 90 s total** | title + summary of ≤ 2 sentences, JSON |

Hex calls OpenCode's plain generation endpoint (`/api/generate`), not an agent session, so no agent
instructions or tool lists are added to the prompt. These are short, simple jobs, and speed is
what matters: the laptop must read about 4k tokens and answer within 60 s.

### Which model

On an Intel i7 with integrated graphics (Vulkan) and 32 GB RAM, memory isn't the limit; speed is.

- **Use 3–4B instruct models, 4-bit quantized (Q4_K_M, ~2.5 GB).** Expect roughly 15–40 s to read
  a 4k-token prompt on the iGPU, which fits every time limit.
- **7–8B models are too slow here.** Reading the summary prompt alone likely takes 60–150 s, so
  summaries time out and live chapters miss their 20 s window.
- **Avoid "thinking" or reasoning variants.** They spend the time limit reasoning before they answer.

| Model | Notes |
|---|---|
| **Qwen3-4B-Instruct-2507** | First choice: good at following instructions and producing JSON, many languages. Use the Instruct-2507 version, not the thinking one |
| Gemma 3 4B Instruct | Many languages, writes summaries well |
| Llama 3.2 3B Instruct / Phi-4-mini (3.8B) | Fine for English-only meetings |

Newer models in the same 3–4B size class work too. Check them with the speed test below.

### Run it with Vulkan (llama.cpp)

`llama-server` from [llama.cpp](https://github.com/ggml-org/llama.cpp/releases) has Vulkan support
that works on Intel graphics. Download the Ubuntu Vulkan x64 build from its releases. It needs
`mesa-vulkan-drivers`, which Hex already needs.

```sh
sudo apt install mesa-vulkan-drivers vulkan-tools
vulkaninfo --summary | grep -i devicename     # should list your Intel GPU

mkdir -p ~/opt && cd ~/opt
gh release download -R ggml-org/llama.cpp -p 'llama-*-bin-ubuntu-vulkan-x64.tar.gz'
tar -xzf llama-*-bin-ubuntu-vulkan-x64.tar.gz && rm llama-*-bin-ubuntu-vulkan-x64.tar.gz
ln -sfn "$(ls -d ~/opt/llama-b* | tail -1)" ~/opt/llama

# OpenAI-compatible API on port 8080; downloads the model on first run
~/opt/llama/llama-server -hf unsloth/Qwen3-4B-Instruct-2507-GGUF:Q4_K_M --alias qwen3-4b \
  -c 8192 -ngl 99 --host 127.0.0.1 --port 8080 --jinja
curl -s http://127.0.0.1:8080/v1/models    # in another terminal: lists qwen3-4b
```

The release build needs glibc ≤ 2.34 and GLIBCXX 3.4.30, so it runs on Ubuntu 22.04.

- `-c 8192`: the summary prompt needs at least 8k of context. Smaller defaults silently cut the
  transcript off. With Ollama, set `OLLAMA_CONTEXT_LENGTH=8192`.
- `-ngl 99`: run on the integrated GPU. Compare with `-ngl 0` (CPU only) and keep the faster one.

Ollama is easier to set up, but its Intel GPU (Vulkan) support is newer and less certain.

### Check the speed before connecting it to Hex

```sh
model=$(ls ~/.cache/llama.cpp/*Qwen3-4B-Instruct-2507*Q4_K_M*.gguf | head -1)
~/opt/llama/llama-bench -m "$model" -p 4096 -n 128 -ngl 99   # integrated GPU
~/opt/llama/llama-bench -m "$model" -p 4096 -n 128 -ngl 0    # CPU only
```

You want **`pp4096` ≥ ~100 tokens/s** (reading the prompt) and **`tg128` ≥ ~8 tokens/s**
(writing). Then a summary finishes in under ~50 s. If it's slower, try a 3B model or switch
between `-ngl 0` and `-ngl 99`.

Give the server a short model name with `--alias qwen3-4b`, so OpenCode can refer to it.

### Install OpenCode V2 and connect it to Hex

Hex only talks to an already running **OpenCode V2** service, which it finds through
`~/.local/state/opencode/service*.json`. Hex never starts OpenCode, and OpenCode 1.x (the
`opencode-ai` npm package) isn't supported. See upstream's
[docs/opencode-compatibility.md](https://github.com/anomalyco/hex/blob/dev/docs/opencode-compatibility.md).
The V2 Linux binary needs glibc ≤ 2.34, so it runs on Ubuntu 22.04.

1. **Install** (into `~/.opencode/bin`, which the installer adds to `PATH`):

   ```sh
   curl -fsSL https://opencode.ai/v2/install | bash
   exec $SHELL -l
   opencode --version
   ```

2. **Add the local model** in `~/.config/opencode/opencode.jsonc`. This is the V2 format for a custom
   OpenAI-compatible provider; llama-server ignores the API key:

   ```jsonc
   {
     "$schema": "https://opencode.ai/config.json",
     "model": "local/qwen3-4b",
     "providers": {
       "local": {
         "name": "Local llama.cpp",
         "package": "@opencode/ai/providers/openai-compatible",
         "settings": {
           "baseURL": "http://127.0.0.1:8080/v1",
           "apiKey": "local"
         },
         "models": {
           "qwen3-4b": { "name": "Qwen3 4B Instruct (local)" }
         }
       }
     }
   }
   ```

   With Ollama instead of llama-server, no provider block is needed: OpenCode finds Ollama at
   `http://127.0.0.1:11434` by itself.

3. **Start the background service** (it listens on `http://127.0.0.1:49374`):

   ```sh
   opencode service start
   opencode service status
   ls -l ~/.local/state/opencode/service*.json   # the file Hex looks for
   ```

   After editing the config, run `opencode service restart`. To start the service at login, add
   `opencode service start` (full path `~/.opencode/bin/opencode`) to GNOME's **Startup
   Applications**.

4. **Turn on summaries in Hex:** Settings → Meetings → After a meeting → **Summaries: on**, then
   choose `local/qwen3-4b` under **Model** (saved as `meetings.opencode_model`). Or from a terminal:

   ```sh
   hex settings set meetings.opencode_model local/qwen3-4b
   ```

5. Turn on the `live-chapters` Lab if you want chapters. Test with **Summarize** on an existing
   meeting first.

| Hex says | Meaning |
|---|---|
| "OpenCode isn't running" | Start it with `opencode service start` |
| "OpenCode answered without JSON" / "invalid JSON" | The model didn't follow the format; use an instruct (not thinking) model |
| A timeout | The model is too slow for the limits above; check `llama-bench` and try a 3B model |

### Caveats

- Upstream says live chapters "have not run in a real recording", so expect rough edges with any
  model. Summaries and titles are more mature.
- The same OpenCode model also serves Modes rewriting in dictation. That runs while you wait for
  the paste, so a 3B model feels noticeably faster there.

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
