# Install the image-bridge skill for Claude Code on Windows (PowerShell 5.1 & pwsh 7).
#
# Usage:
#   pwsh -NoProfile -File .\install.ps1 [--provider gemini|gpt]
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 [-Provider gemini|gpt]
#
# Copies the skill into $HOME\.claude\skills\image-bridge\ (idempotent).

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$defaultProvider = ''
$i = 0
while ($i -lt $args.Count) {
    $arg = [string]$args[$i]
    $lower = $arg.ToLowerInvariant()
    if ($lower -eq '-h' -or $lower -eq '--help' -or $lower -eq '-help') {
        Write-Host 'usage: .\install.ps1 [--provider gemini|gpt]'
        exit 0
    } elseif ($lower -eq '--provider' -or $lower -eq '-provider') {
        if ($i + 1 -ge $args.Count) {
            [Console]::Error.WriteLine('install.ps1: --provider needs a value (gemini or gpt)')
            exit 2
        }
        $defaultProvider = [string]$args[$i + 1]
        $i += 2
    } elseif ($lower.StartsWith('--provider=')) {
        $defaultProvider = $arg.Substring(11)
        $i += 1
    } else {
        [Console]::Error.WriteLine("install.ps1: unknown arg: $arg")
        exit 2
    }
}

$repoRoot = $PSScriptRoot
$src = Join-Path (Join-Path $repoRoot 'skills') 'image-bridge'
$skillsRoot = Join-Path (Join-Path $HOME '.claude') 'skills'
$dst = Join-Path $skillsRoot 'image-bridge'

if (-not (Test-Path -LiteralPath (Join-Path $src 'SKILL.md') -PathType Leaf)) {
    [Console]::Error.WriteLine("install.ps1: could not find $src\SKILL.md - run this from the cloned repo.")
    exit 1
}

New-Item -ItemType Directory -Path $skillsRoot -Force | Out-Null
if (Test-Path -LiteralPath $dst) {
    Remove-Item -LiteralPath $dst -Recurse -Force
}
Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force

if (-not [string]::IsNullOrWhiteSpace($defaultProvider)) {
    $norm = $defaultProvider.Trim().ToLowerInvariant()
    if ($norm -ne 'gemini' -and $norm -ne 'gpt') {
        [Console]::Error.WriteLine("install.ps1: unknown provider '$defaultProvider' (expected: gemini or gpt)")
        exit 2
    }
    [System.IO.File]::WriteAllText((Join-Path $dst 'provider'), "$norm`n", (New-Object System.Text.UTF8Encoding($false)))
}

Write-Host "Installed image-bridge skill -> $dst"
$providerFile = Join-Path $dst 'provider'
if (Test-Path -LiteralPath $providerFile -PathType Leaf) {
    Write-Host "Default provider set to: $((Get-Content -LiteralPath $providerFile -First 1).Trim())"
}

$ready = $false
Write-Host ''
if (Get-Command 'agy' -ErrorAction SilentlyContinue) {
    Write-Host 'OK: agy CLI detected (Gemini / Nano Banana backend available)'
    $ready = $true
} else {
    Write-Host 'Note: agy CLI not found (optional - needed for --provider gemini / Nano Banana)'
}

$codex = Get-Command 'codex' -ErrorAction SilentlyContinue
if ($codex) {
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $null | & $codex.Source login status *> $null
    $codexOk = ($LASTEXITCODE -eq 0)
    $ErrorActionPreference = $prev
    if ($codexOk) {
        Write-Host 'OK: codex CLI detected and logged in (GPT Image backend available)'
        $ready = $true
    } else {
        Write-Host 'Warning: codex CLI found, but not logged in. Run: codex login'
    }
} else {
    Write-Host 'Note: codex CLI not found (optional - needed for --provider gpt / GPT Image)'
}

if (-not $ready) {
    Write-Host ''
    Write-Host 'Neither agy nor a logged-in codex CLI was detected. Install at least one:'
    Write-Host '  Gemini (Nano Banana): install Google Antigravity CLI (agy) and run: agy login'
    Write-Host '  GPT Image:            npm install -g @openai/codex && codex login'
    exit 0
}

Write-Host ''
Write-Host 'Test it:'
Write-Host "  pwsh -NoProfile -File `"$dst\bin\image-gen.ps1`" `"a red balloon on a blue sky`" `"$env:TEMP\test.png`""
