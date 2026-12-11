# image-bridge

[![No API Key](https://img.shields.io/badge/API%20Key-Not%20Required-2ea44f?style=flat-square)](#install-the-skill)
[![Gemini / Nano Banana](https://img.shields.io/badge/Google%20Gemini-Nano%20Banana-4285F4?style=flat-square&logo=google&logoColor=white)](#gemini-vs-gpt)
[![OpenAI / GPT Image](https://img.shields.io/badge/ChatGPT-GPT%20Image-10a37f?style=flat-square&logo=openai&logoColor=white)](#gemini-vs-gpt)
[![License: MIT](https://img.shields.io/badge/License-MIT-gray?style=flat-square)](./LICENSE)

**Generate images from any coding agent using the AI subscription you already pay for — no API key, no per-image billing.**

Works with **Google / Gemini** (Nano Banana via `agy`) and **ChatGPT** (GPT Image via `codex`). One skill, switch subscriptions anytime.

---

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/flow-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="./assets/flow-light.svg">
  <img alt="How image-bridge works: Claude Code, Cursor, Bash, or Python call image-gen, which routes to Nano Banana (Google/Gemini sub) or GPT Image (ChatGPT sub) and outputs out.png." src="./assets/flow-light.svg" width="100%">
</picture>

> **No API keys. No extra bills.**  
> Already paying for Google AI / Gemini or ChatGPT? That's all you need.

---

## Install the skill

### 1. Add the skill (one command — works for Claude Code, Cursor, Codex, Antigravity & more)

```bash
npx skills add https://github.com/DominikBritz/image-bridge
```

<details>
<summary>Prefer pasting a prompt to your agent, or installing without <code>npx</code>?</summary>

**Paste into your agent:**
```text
Install the image-bridge skill from https://github.com/DominikBritz/image-bridge, check whether `agy` (Gemini) or `codex` (ChatGPT) is logged in, and generate a quick test image at /tmp/test.png.
```

**Manual (without `npx`):**
```bash
# macOS / Linux / Git Bash
git clone https://github.com/DominikBritz/image-bridge.git
cd image-bridge
./install.sh --provider gemini   # or: --provider gpt
```
```powershell
# Windows PowerShell (pwsh or Windows PowerShell 5.1)
git clone https://github.com/DominikBritz/image-bridge.git
cd image-bridge
.\install.ps1 --provider gemini  # or: --provider gpt
```

</details>

### 2. Log in to your subscription CLI (one is enough)

```bash
# Google / Gemini sub (Nano Banana) — macOS, Linux & Windows
agy login

# ChatGPT sub (GPT Image)
npm install -g @openai/codex && codex login   # Windows, Linux & macOS (or: brew install codex)
```

### 3. Ask your agent for an image

> *"Generate a photorealistic ceramic espresso cup on warm oak wood, soft morning light."*

Your agent automatically invokes the skill and reads the finished PNG back in.

---

## Gemini vs. GPT

| | 🍌 Gemini (Nano Banana) | 🎨 GPT (GPT Image) |
| :--- | :--- | :--- |
| **Subscription** | Google / Gemini (`agy login`) | ChatGPT Plus / Pro / Team (`codex login`) |
| **Switch flag** | `--provider gemini` | `--provider gpt` |
| **Typical speed** | ~30–60 seconds | ~1–6 minutes |
| **Reference images** | `--ref image.png` | `--ref image.png` |
| **`--size WxH`** | Aspect-ratio hint (e.g. `1536x1024` → `3:2`) | Size hint |

---

## Switch subscriptions or use from scripts

Works on macOS/Linux (`bin/image-gen`) and Windows PowerShell (`bin/image-gen.ps1`, no Git Bash required):

```bash
# Pick a provider per call (macOS / Linux / Git Bash)
image-gen "a red balloon" /tmp/out.png --provider gemini
image-gen "a red balloon" /tmp/out.png --provider gpt

# Match an existing mascot, logo or style
image-gen "The mascot from reference 1 waving from a sunny window sill" /tmp/out.png --ref ./mascot.png

# Change the default permanently (one word in the skill's `provider` file)
echo gemini > <skill-dir>/provider   # or: gpt
```

```powershell
# Windows PowerShell (pwsh or Windows PowerShell 5.1)
pwsh -NoProfile -File <skill-dir>\bin\image-gen.ps1 "a red balloon" "$env:TEMP\out.png" --provider gemini
```

---

<details>
<summary><strong>Details, aliases &amp; caveats</strong></summary>

- **Provider priority:** `--provider` → `$IMAGE_PROVIDER` → `<skill-dir>/provider` → auto-detect installed CLI.
- **Aliases:** `nano-banana` / `agy` → `gemini`; `openai` / `codex` → `gpt`. `bin/gpt-image-2` stays as a backwards-compatible alias to `bin/image-gen`.
- **Direct agent shortcut:** Running inside Antigravity with `gemini`? Call `image-generator` directly. Running inside Codex with `gpt`? Call `image_generation` directly.
- **Cross-platform:** Works on macOS, Linux, and Windows — `bin/image-gen` for Bash/Git Bash/WSL, and `bin/image-gen.ps1` for native PowerShell (`pwsh` 7 and Windows PowerShell 5.1, no Git Bash required).
- **PNG output:** If the backend returns JPEG/WebP bytes for a `.png` target, `image-gen` converts it automatically (`sips` / `magick` / `ffmpeg` on Unix; built-in `.NET System.Drawing` on Windows).
- **Use on `$PATH`:** `ln -s "$PWD/skills/image-bridge/bin/image-gen" /usr/local/bin/image-gen`
- **Quota &amp; ToS:** Uses consumer subscription limits and is subject to Google's / OpenAI's terms of service. Nano Banana images include Google's invisible SynthID watermark.
- **Origin:** Independent fork of [oakplank/gpt-image-bridge](https://github.com/oakplank/gpt-image-bridge).

</details>

## License

MIT — see [LICENSE](./LICENSE).
