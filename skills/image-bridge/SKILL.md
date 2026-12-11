---
name: image-bridge
description: Use when the user asks for an image, mockup, logo, avatar, hero image, illustration, diagram, visual reference, or any generated picture, or when a design skill needs an image produced. Bridges to Google's Nano Banana (via the agy CLI and a Google/Gemini subscription) or OpenAI's GPT Image (via the codex CLI and a ChatGPT subscription) — no API key required.
---

# image-bridge

**Running as Antigravity with `gemini`?** Don't shell out to the bridge — invoke your built-in `image-generator` subagent directly.
**Running as Codex with `gpt`?** Don't shell out to the bridge — call your own `image_generation` tool directly.
The bridge is for every other agent (Claude Code, cross-provider runs) and shell/Python automation scripts.

This skill generates images using your existing **Google/Gemini** subscription (`agy` CLI → `image-generator` / Nano Banana) or **ChatGPT** subscription (`codex` CLI → `image_generation` / GPT Image), with no API key and no per-image billing.

## When to use

Invoke the wrapper any time the user wants an image produced. Examples:

- "Generate a hero image for..."
- "Make me a mockup of..."
- "I need an avatar / logo / illustration / diagram of..."
- "Show me what X would look like"
- "Put this character / logo / product in a new scene" — pass the existing image with `--ref`
- A design skill is driving an image-first workflow and needs an image generated

Do **not** invoke it for:

- Small programmatic PNGs (1px dots, solid-color placeholders, charts) — write those directly with a few lines of Python.
- Pixel-exact edits of an existing photo.

## How to call it

**macOS / Linux / Git Bash / WSL:**
```bash
<skill-dir>/bin/image-gen "<prompt>" <absolute-output-path.png> [--provider gemini|gpt] [--size WxH] [--ref <image> ...]
```

**Windows PowerShell (`pwsh` or `powershell.exe`):**
```powershell
pwsh -NoProfile -File <skill-dir>\bin\image-gen.ps1 "<prompt>" <absolute-output-path.png> [--provider gemini|gpt] [--size WxH] [--ref <image> ...]
```

(`bin/gpt-image-2` is kept as a backwards-compatible bash alias pointing to `bin/image-gen`. `image-gen.ps1` accepts both `--flag` and PowerShell `-Flag` syntax and requires no Git Bash or WSL.)

### Provider selection

Resolution order (first match wins):

1. `--provider gemini` or `--provider gpt` on the command line (aliases: `nano-banana`/`agy` → `gemini`, `openai`/`codex` → `gpt`)
2. `IMAGE_PROVIDER` environment variable
3. First non-comment line in `<skill-dir>/provider` (e.g. `gemini` or `gpt`)
4. Auto-detect installed CLI (`agy` if only `agy` is installed, otherwise `gpt`)

To switch subscriptions across all callers, edit the single word in `<skill-dir>/provider` (or set `IMAGE_PROVIDER`).

### Arguments & tips

- **Prompt** should be dense and art-directed: composition, lighting, camera/lens, mood, style reference. Terse prompts produce generic output.
- **Output path** must be absolute. `/tmp/` (or `$env:TEMP` on Windows) works for throwaways; a project-local directory for kept assets. If the target ends in `.png` and the backend returned JPEG/WebP bytes, both wrappers convert it to a real PNG automatically (`sips`/`magick`/`ffmpeg` in Bash; built-in `.NET System.Drawing` or fallback converters in PowerShell).
- **Reference images (`--ref`)** — attaches a PNG, JPEG or WebP to the request; repeat it for several. Say in the prompt what to take from each one, in order ("reference 1: the mascot's look; reference 2: the colour palette"). Crop each reference to the element that matters before passing it — a whole screenshot invites the model to copy its layout and text. A missing file stops the wrapper with exit code 2 before any CLI runs.
- **Size (`--size WxH`)** — optional. For `gemini` (Nano Banana), `WxH` is passed as an aspect-ratio hint (e.g. `1536x1024` → `3:2 landscape`); output dimensions follow the model's standard resolutions rather than exact pixels. For `gpt`, it is passed as a size request to Codex.
- **Timeouts:**
  - `gemini` (`agy`): typically 30–60 seconds.
  - `gpt` (`codex`): routinely 1–6 minutes (Codex reasons before calling the image tool). Set the shell timeout generously (up to `600000 ms`) and always keep `< /dev/null` on background calls.
- The wrapper prints the absolute output path to stdout on success, or the last 30 lines of the log to stderr on failure.

Example with a reference image:

```bash
<skill-dir>/bin/image-gen \
  "The mascot from reference 1, unchanged in shape and colours, waving from a sunny window sill. Flat vector style, plain cream background, no text." \
  /tmp/mascot-window.png --provider gemini --size 1536x1024 --ref /path/to/mascot-cropped.png
```

After the wrapper returns, read the PNG back into context to inspect it before using it.

## Under the hood

- **`gemini` backend:** stages any `--ref` files into a private temp directory (`ref-1.png`, …) and runs `agy --dangerously-skip-permissions --disable-slash-commands --effort low -p ...` inside that temp dir, instructing Antigravity to invoke its `image-generator` subagent (Nano Banana) and copy the result to `out.png`. The wrapper converts to PNG if needed and copies to the final path.
- **`gpt` backend:** runs `codex exec --skip-git-repo-check -s workspace-write -C <temp-dir> [--image=<ref> ... --] "<prompt>" </dev/null`, instructing Codex to call `image_generation` and save `out.png` inside the temp dir. The wrapper copies it to the final path.

In both cases the previous output file is only overwritten once a new non-empty image exists.

## Prerequisites (user-side)

Install at least one backend:

- **Gemini (Nano Banana):** Google Antigravity CLI (`agy`) on `PATH`, logged in via `agy login`.
- **GPT Image:** Codex CLI (`brew install codex` or `npm install -g @openai/codex`) on `PATH`, logged in via `codex login` (`codex login status` reports "Logged in using ChatGPT").

## Cost & caveats

- **No API spend.** Calls consume your Google/Gemini or ChatGPT subscription quota, not billed API credits.
- **Watermarks / metadata:** Nano Banana images carry Google's invisible SynthID watermark.
- Still subject to subscription rate limits — don't burn quota on throwaways.
