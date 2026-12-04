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

## Local AI model for meeting summaries and live chapters

Meeting titles, summaries, and the `live-chapters` Lab need an AI model. On Linux, Hex sends the
transcript to **OpenCode**, which forwards it to the model you configure. That model can run
locally, so nothing leaves the laptop.

**Tested setup:** Qwen3.5-4B (4-bit), thinking off, served by Intel's **OpenVINO Model Server** on
the integrated GPU, connected through OpenCode V2. A 15-minute meeting's summary takes **~27 s**,
inside Hex's 60 s limit.

| Laptop | Value |
|---|---|
| CPU / GPU | Intel Core i7, Meteor Lake, Intel Arc Graphics (integrated, shared memory) |
| RAM | 32 GB |
| System | Ubuntu 22.04, kernel 6.8, X11, Mesa 25.0.7 |

### What Hex asks of the model (from the Hex 3.5.2 source)

| Feature | Text per request | Time limit | Returns |
|---|---|---|---|
| Live chapters (every ~3 min of meeting) | ≤ 3,600 chars (~1k tokens) | **20 s** | 2–6 word chapter name, JSON |
| Chapter boundary refining (after the meeting) | ≤ 6,000 chars | 30 s per call | line numbers, JSON |
| Title | ≤ 5,000 chars (~1.5k tokens) | 30 s | `{"title": …}` |
| Summary | ≤ 12,000 chars (~3k tokens) | **60 s per call, 90 s total** | title + summary of ≤ 2 sentences, JSON |

Hex calls OpenCode's plain generation endpoint, not an agent session, so no agent instructions or
tool lists are added to the prompt. Reading the prompt is most of the work: about 3k tokens must be
read and answered within 60 s.

- **Summaries are short by design:** a title of up to 8 words and at most two sentences, in the
  language spoken in the meeting. There is no setting to make them longer. For full minutes, see
  [Detailed minutes](#detailed-minutes) below.
- **Live chapters need a longer meeting.** The model reads each 3 minutes of meeting (with at least
  40 new words), and a new chapter must be heard on two passes in a row and last at least 90 s.
  The first chapter appears after ~3 minutes, a second one after ~9 minutes at the earliest. Under
  3 minutes there are no chapters; they pay off in meetings of 15+ minutes with several topics.

### 1. Upgrade the Intel graphics driver (Mesa)

Ubuntu 22.04 ships Mesa 23.2. On Meteor Lake (Intel Arc integrated graphics) it hangs the GPU as
soon as a model runs on it: Ollama/llama.cpp fail with `vk::DeviceLostError`, and `dmesg` shows
`i915 … GPU HANG … in llama-server`. Mesa 25 fixes this. The `kisak-mesa` PPA no longer builds for
22.04; use `ppa:kisak/turtle`, which does:

```sh
glxinfo -B | grep -i 'version string'      # needs mesa-utils; "Mesa 23.2.1…" = too old
sudo add-apt-repository ppa:kisak/turtle
sudo apt update
sudo apt full-upgrade --simulate | grep -i mesa   # preview: only Mesa / graphics packages
sudo apt full-upgrade
sudo reboot
```

Check after the reboot:

```sh
glxinfo -B | grep -i 'version string'      # "Mesa 25.0.7 - kisak-mesa PPA" or newer
sudo dmesg | grep -i 'gpu hang'            # should print nothing, also after running a model
```

### 2. Run the model with OpenVINO Model Server

[OpenVINO Model Server](https://github.com/openvinotoolkit/model_server) (OVMS) is Intel's own
inference server. It runs on the integrated GPU through Intel's GPU compute path instead of Vulkan,
and serves an OpenAI-compatible API. Intel publishes models already converted for it on
[Hugging Face](https://huggingface.co/OpenVINO), including `OpenVINO/Qwen3.5-4B-int4-ov`.

Install Docker if needed (`sudo apt install docker.io && sudo usermod -aG docker $USER`, then log
out and in). Start the server; the first start downloads about 2.5 GB into `~/models`:

```sh
mkdir -p ~/models
docker run -d --name ovms --restart unless-stopped --user $(id -u):$(id -g) \
  --device /dev/dri --group-add $(stat -c '%g' /dev/dri/renderD128) \
  -p 127.0.0.1:8000:8000 -v ~/models:/models:rw \
  openvino/model_server:2026.5.0-gpu \
  --source_model OpenVINO/Qwen3.5-4B-int4-ov --model_repository_path /models \
  --rest_port 8000 --target_device GPU

docker logs -f ovms                                        # wait until loaded, then Ctrl+C
curl -s http://127.0.0.1:8000/v1/models | jq -r '.data[].id'   # OpenVINO/Qwen3.5-4B-int4-ov
```

- `--restart unless-stopped` starts it again after every reboot.
- Write the `--device` and `--group-add` flags out as above. Putting them in a shell variable
  fails in zsh (`unknown flag: --device /dev/dri --group-add …`), because zsh doesn't split
  variables into words.
- If the name `ovms` is taken by a failed attempt, remove it with `docker rm -f ovms` first.
- If Ollama also runs, stop it (`sudo systemctl disable --now ollama`): both share the same GPU
  memory.

**Speed test** with a ~3k-token dummy transcript, the size of a real summary request:

```sh
P="$(printf 'Title and summarize this meeting in at most two sentences. Answer only JSON {"title":"...","summary":"..."}.\n\nMeeting transcript:\n\n'; \
     yes 'Them: We discussed the release plan, the budget, and who owns the database migration next week.' | head -c 12000)"
jq -n --arg p "$P" '{model:"OpenVINO/Qwen3.5-4B-int4-ov", reasoning_effort:"none", stream:false,
                     messages:[{role:"user", content:$p}]}' > /tmp/req.json
time curl -s http://127.0.0.1:8000/v1/chat/completions -H 'Content-Type: application/json' -d @/tmp/req.json \
  | jq '{answer: .choices[0].message.content, usage}'
```

Run the `time curl` line twice; the second run is the real speed (the first includes warm-up).
Expect `completion_tokens` around 40–50 and a total under ~45 s. A third identical run finishes
in ~5 s because OVMS reuses the text it already read (`cached_tokens`); that isn't the real speed,
but it does make **Regenerate summary** fast.

### 3. Install OpenCode V2 and connect it to OVMS

Hex only talks to an already running **OpenCode V2** service, which it finds through
`~/.local/state/opencode/service*.json`. Hex never starts OpenCode, and OpenCode 1.x (the
`opencode-ai` npm package) isn't supported. See upstream's
[docs/opencode-compatibility.md](https://github.com/anomalyco/hex/blob/dev/docs/opencode-compatibility.md).
The V2 Linux binary needs glibc ≤ 2.34, so it runs on Ubuntu 22.04.

1. **Install** (into `~/.opencode/bin`, which the installer adds to `PATH`):

   ```sh
   curl -fsSL https://opencode.ai/v2/install | bash
   exec $SHELL -l
   opencode --version    # 2.x
   ```

2. **Configure** `~/.config/opencode/opencode.jsonc`. An old 1.x file (`opencode.json` with
   `"provider"`, `"npm"`, `"options"`) uses a different format; move it aside first
   (`mv ~/.config/opencode/opencode.json ~/.config/opencode/opencode.json.v1-backup`).

   ```jsonc
   {
     "$schema": "https://opencode.ai/config.json",
     "model": "ovms/OpenVINO/Qwen3.5-4B-int4-ov",
     "providers": {
       "ovms": {
         "name": "OpenVINO (Intel GPU)",
         "package": "@opencode/ai/providers/openai-compatible",
         "settings": { "baseURL": "http://127.0.0.1:8000/v1" },
         "models": {
           "OpenVINO/Qwen3.5-4B-int4-ov": {
             "body": { "reasoning_effort": "none" }   // thinking off: required
           }
         }
       }
     }
   }
   ```

   `"reasoning_effort": "none"` turns thinking off (OVMS passes it to the model as
   `enable_thinking: false`). Without it, Qwen3.5 writes ~500 hidden reasoning tokens before
   answering, and every summary times out.

3. **Start the background service** (it listens on `http://127.0.0.1:49374`):

   ```sh
   opencode service start
   opencode service status
   ls -l ~/.local/state/opencode/service*.json   # the file Hex looks for
   opencode run "Say hi in three words"           # checks the config and the OVMS connection
   ```

   After editing the config, run `opencode service restart`.

4. **Start it automatically at login** with a systemd user unit. It runs the same
   `opencode service start`, so Hex still finds the service file:

   ```sh
   mkdir -p ~/.config/systemd/user
   cat > ~/.config/systemd/user/opencode.service <<'EOF'
   [Unit]
   Description=OpenCode V2 background service (for Hex)

   [Service]
   Type=oneshot
   RemainAfterExit=yes
   ExecStart=%h/.opencode/bin/opencode service start
   ExecStop=%h/.opencode/bin/opencode service stop

   [Install]
   WantedBy=default.target
   EOF
   opencode service stop            # let systemd own it from now on
   systemctl --user daemon-reload
   systemctl --user enable --now opencode.service
   systemctl --user status opencode.service --no-pager
   opencode service status
   ```

   OVMS starts by itself: Docker starts at boot (`systemctl is-enabled docker` should say
   `enabled`; if not, `sudo systemctl enable docker`), and `--restart unless-stopped` brings the
   container back. Check with `docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' ovms`.

### 4. Turn on summaries in Hex

Settings → Meetings → After a meeting → **Summaries: on**, then choose
`ovms/OpenVINO/Qwen3.5-4B-int4-ov` under **Model**. Hex uses this setting, not OpenCode's default
`model`. From a terminal:

```sh
hex settings set meetings.opencode_model ovms/OpenVINO/Qwen3.5-4B-int4-ov
```

Test it with **Regenerate summary** on an existing meeting; there's no need to record a new one.
Turn on the `live-chapters` Lab if you want chapters.

### Which model, and measured speeds

| Setup (summary of a ~3k-token transcript) | Total | Verdict |
|---|---|---|
| **OVMS, Qwen3.5-4B int4, thinking off** | **27 s** | ✅ Used |
| Ollama (Vulkan), Qwen3.5-4B, thinking off | 33 s | Works |
| Ollama (Vulkan), Qwen3-4B-Instruct-2507 | 51 s | Too close to the 60 s limit |
| Ollama, Qwen3.5-4B, thinking on (default) | > 60 s | ❌ Times out |
| CPU only (Ollama, `num_gpu=0`) | 143 s | ❌ Times out |
| Ollama (Vulkan) on Mesa 23.2 | GPU hang | ❌ Upgrade Mesa (step 1) |

- **4B is the right size.** Smaller 1–2B models are 2–3× faster but write flatter summaries, break
  the JSON format more often, and are noticeably worse outside English. Speed beyond the time limit
  isn't visible anyway, since the summary is written in the background after the meeting.
- **7–9B models are too slow** on this integrated GPU: reading the summary prompt alone takes about
  a minute.
- **Thinking must be off.** With thinking on, the model spends the time limit reasoning.
- If OVMS can't load Qwen3.5 (newer model design), use `OpenVINO/Qwen3-4B-int4-ov` instead, with
  the same `reasoning_effort` setting.

### Alternatives

- **Ollama:** easiest to install, and OpenCode finds it at `http://127.0.0.1:11434` by itself.
  On this laptop it was ~20% slower than OVMS. It also needs the Mesa upgrade, and
  `Environment="OLLAMA_CONTEXT_LENGTH=8192"` in its systemd unit (`sudo systemctl edit ollama`),
  so the summary prompt isn't cut off. Turning thinking off through OpenCode (Ollama's
  OpenAI-compatible API with `reasoning_effort: "none"`) wasn't verified here.
- **llama.cpp with Vulkan:** this is the engine Ollama uses, so expect Ollama's speed. The
  `llama-*-bin-ubuntu-vulkan-x64.tar.gz` release build runs on Ubuntu 22.04:
  `llama-server -hf unsloth/Qwen3-4B-Instruct-2507-GGUF:Q4_K_M -c 8192 -ngl 99 --host 127.0.0.1 --port 8080 --jinja`,
  then point an OpenCode provider at `http://127.0.0.1:8080/v1`.
- **llama.cpp with SYCL** (Intel oneAPI): not tested. It needs the oneAPI toolkit (several GB) or
  the `ghcr.io/ggml-org/llama.cpp:server-intel` image, and is unlikely to beat OpenVINO on this chip.
- **IPEX-LLM** (Intel's Ollama/llama.cpp builds): archived in January 2026; skip it.
- **The NPU** ("Intel AI Boost"): slow at reading long prompts, so not useful for summaries.

### Detailed minutes

Hex's summary is a two-sentence label. For full minutes, give the saved transcript (Markdown; the
meeting's menu shows where it is) to OpenCode directly. Outside Hex there's no 60 s limit, so a
long meeting takes a minute or two:

```sh
opencode run "Read $HOME/path/to/meeting.md and write meeting minutes: key topics, decisions, \
action items with owners, open questions. Use the meeting's language."
```

### Troubleshooting

| Problem | Fix |
|---|---|
| "OpenCode isn't running" | `opencode service start` |
| Summary times out | Thinking is probably on: check `"reasoning_effort": "none"` in `opencode.jsonc`, then `opencode service restart`. Re-run the speed test |
| "OpenCode answered without JSON" / "invalid JSON" | The model didn't follow the format; use a 4B model, not a smaller one |
| `vk::DeviceLostError`, `GPU HANG` in `dmesg` | Mesa is too old; see step 1 |
| `docker: unknown flag: --device /dev/dri --group-add …` | zsh didn't split a variable; write the flags out (step 2) |
| OVMS answers nothing | `docker logs ovms \| tail -20`; the model may still be downloading or loading |

### Caveats

- Upstream says live chapters "have not run in a real recording", so expect rough edges. Summaries
  and titles are more mature.
- The same OpenCode model also serves Modes rewriting in dictation, which runs while you wait for
  the paste.

## Bonus: LikeC4 diagrams in VS Code chat (Continue + local model)

The same OVMS server (see [Local AI model](#local-ai-model-for-meeting-summaries-and-live-chapters))
can power [Continue](https://www.continue.dev/) in VS Code, and Continue can query
[LikeC4](https://likec4.dev/) architecture models through LikeC4's MCP server. Then you can ask
things like *"list all incoming relationships of the backend api"* about your own `.c4` files,
without sending them anywhere. This setup is tested on the same laptop.

### LikeC4's MCP server: what doesn't work

- **The VS Code extension's built-in MCP server isn't usable from Continue.** It registers itself
  only with VS Code's own MCP support (Copilot chat), over stdio, and doesn't listen on any port.
- **`http://localhost:33335/mcp` only exists if you start `likec4 mcp --http` yourself.** Pointing
  Continue at it otherwise fails to connect.

Instead, let Continue start the official `@likec4/mcp` package itself.

### 1. Node.js 22

`@likec4/mcp` (1.61) needs **Node.js ≥ 22.23.3**; Ubuntu 22.04's own `nodejs` is version 12.
Install a current one with nvm:

```sh
curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
exec $SHELL -l
nvm install 22 && nvm alias default 22
node -v; which npx          # note the full npx path for the config below

npx -y @likec4/mcp -h       # downloads it and prints the options
```

### 2. Configure Continue

`~/.continue/config.yaml`:

```yaml
name: Local
version: 1.0.0
schema: v1
models:
  - name: Qwen3.5 4B (OpenVINO)
    provider: openai
    model: OpenVINO/Qwen3.5-4B-int4-ov
    apiBase: http://127.0.0.1:8000/v1
    apiKey: none
    roles: [chat, edit, apply]
    capabilities: [tool_use]          # without it, Continue sends no tools
    defaultCompletionOptions:
      contextLength: 16384            # agent prompt + tool list need the room
    requestOptions:
      extraBodyProperties:
        reasoning_effort: none        # remove to let it think: slower, better tool choices
mcpServers:
  - name: likec4
    type: stdio
    command: /home/YOU/.nvm/versions/node/v22.X.Y/bin/npx      # from `which npx`
    args: ["-y", "@likec4/mcp"]
    env:
      LIKEC4_WORKSPACE: /home/YOU/path/to/your/likec4-workspace
      PATH: /home/YOU/.nvm/versions/node/v22.X.Y/bin:/usr/bin:/bin
```

- Use full paths: VS Code started from the desktop doesn't load your shell settings, so it may
  not find nvm's `npx`.
- `LIKEC4_WORKSPACE` is the folder with your `.c4` files. Without it, the server reads the folder
  it was started in.

Reload VS Code (Ctrl+Shift+P → **Developer: Reload Window**).

### 3. Turn it on in Continue

1. Continue's settings → MCP servers: `likec4` shows as connected.
2. **Enable it there.** A connected server whose tools aren't enabled sends nothing to the model,
   which then says it can't find the tools.
3. In the chat, choose **Agent** mode; Chat mode never sends tools. In the tools menu, set the
   likec4 tools to *Automatic* (they only read).
4. Test: *"Use the likec4 tools: call list-projects, then read-project-summary, and tell me which
   elements and views my model has."* Tool-call cards appear in the chat. An answer without them
   came from the model's memory.

**With a 4B model:** 22 tools make a long list, which slows the model and makes it less reliable.
Keep about five enabled (`list-projects`, `read-project-summary`, `search-element`,
`read-element`, `find-relationships`), and name the tool in the question if it doesn't pick one.
The first message in a chat is slow (the tool list is long); follow-ups are faster because OVMS
reuses text it already read. For multi-step questions or larger edits,
`OpenVINO/Qwen3.5-9B-int4-ov` in a second OVMS container on another port is clearly better.

### Editing diagrams

LikeC4's MCP tools only read: search, relationship queries, analysis, plus `preview-view` (renders
a view from DSL text without saving) and `open-view`. Edits go through Continue's own file tools:

1. `read-element` / `read-view` return a `sourceLocation` (file and line).
2. Continue edits that `.c4` file and shows a diff to accept or reject.
3. `preview-view` checks a new view before it's written; the LikeC4 extension flags syntax errors
   in VS Code's **Problems** panel afterwards.

Example: *"Use read-element to find where `backend` is defined, then add a relationship from
`backend` to `queue` titled "publishes events" in the same file."*

A 4B model barely knows the LikeC4 DSL, so keep edits small and review every diff. LikeC4
publishes a DSL reference as an agent skill (`npx skills add https://likec4.dev/`); add it as a
Continue rule (`.continue/rules/`) or attach it with `@` so the model writes valid syntax.

### Troubleshooting

| Problem | Fix |
|---|---|
| Continue: likec4 "failed to connect" | Don't use port 33335; use the stdio config above. Check `node -v` ≥ 22 and the full `npx` path |
| Connected, but the model can't find the tools | Enable the server in Continue's MCP settings; use Agent mode; check `capabilities: [tool_use]` |
| The model answers without calling tools | Fewer tools enabled, name the tool in the question, or let it think / use 9B |
| No tool calls even in a direct test | `curl` OVMS with a `tools` field and check `.choices[0].message.tool_calls`; see `docker logs ovms` |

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
