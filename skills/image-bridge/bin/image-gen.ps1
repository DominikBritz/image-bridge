# Generate an image via Google Antigravity's Nano Banana (agy CLI, Google/Gemini
# subscription) or OpenAI's GPT Image (codex CLI, ChatGPT subscription) — no API key.
#
# Compatible with PowerShell 7+ (pwsh) and Windows PowerShell 5.1.
#
# Usage:
#   pwsh -NoProfile -File image-gen.ps1 "<prompt>" <output.png> [--provider gemini|gpt] [--size WxH] [--ref <image> ...]
#
# Provider selection priority:
#   1. --provider gemini|gpt (or -Provider)
#   2. IMAGE_PROVIDER environment variable
#   3. First non-comment line in ../provider (beside bin/)
#   4. Auto-detect installed CLI (falls back to gpt if both are installed)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-Usage {
    [Console]::Error.WriteLine('usage: image-gen.ps1 "<prompt>" <output.png> [--provider gemini|gpt] [--size WxH] [--ref <image> ...]')
    [Console]::Error.WriteLine('')
    [Console]::Error.WriteLine('options:')
    [Console]::Error.WriteLine('  --provider <gemini|gpt>   Backend subscription to use (aliases: nano-banana/agy, openai/codex).')
    [Console]::Error.WriteLine('                            Overrides $env:IMAGE_PROVIDER and ../provider.')
    [Console]::Error.WriteLine('  --size <WxH>              Target size or aspect ratio hint (e.g. 1536x1024).')
    [Console]::Error.WriteLine('  --ref <image>             Reference image (PNG, JPEG or WebP); repeatable.')
    [Console]::Error.WriteLine('  -h, --help                Show this help.')
}

function Write-Err([string]$Message) {
    [Console]::Error.WriteLine($Message)
}

function Normalize-Provider([string]$Raw) {
    if ($null -eq $Raw) { return $null }
    $val = $Raw.Trim().ToLowerInvariant()
    switch ($val) {
        { $_ -in @('gemini', 'nano-banana', 'nanobanana', 'agy', 'google') } { return 'gemini' }
        { $_ -in @('gpt', 'openai', 'codex') } { return 'gpt' }
        default { return $null }
    }
}

function Get-Gcd([int]$A, [int]$B) {
    while ($B -ne 0) {
        $t = $A % $B
        $A = $B
        $B = $t
    }
    return $A
}

function Format-SizeHint([string]$Size) {
    if ($Size -match '^([0-9]+)[xX]([0-9]+)$') {
        $w = [int]$Matches[1]
        $h = [int]$Matches[2]
        if ($w -gt 0 -and $h -gt 0) {
            $g = Get-Gcd $w $h
            $rw = [int]($w / $g)
            $rh = [int]($h / $g)
            if ($w -gt $h) { $orient = 'landscape' }
            elseif ($h -gt $w) { $orient = 'portrait' }
            else { $orient = 'square' }
            return "${w}x${h} (${rw}:${rh} ${orient})"
        }
    }
    return $Size
}

function Find-Cli([string]$Name) {
    $cmd = Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $cmd) {
        $cmd = Get-Command -Name $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    }
    return $cmd
}

function Test-PngFile([string]$Path) {
    try {
        $stream = [System.IO.File]::OpenRead($Path)
        try {
            $buf = New-Object byte[] 4
            $read = $stream.Read($buf, 0, 4)
            return ($read -eq 4 -and $buf[0] -eq 0x89 -and $buf[1] -eq 0x50 -and $buf[2] -eq 0x4E -and $buf[3] -eq 0x47)
        } finally {
            $stream.Dispose()
        }
    } catch {
        return $false
    }
}

function Copy-AsOutput([string]$Src, [string]$Dst) {
    if ($Dst.ToLowerInvariant().EndsWith('.png') -and -not (Test-PngFile $Src)) {
        # 1. Native .NET System.Drawing conversion (built into Windows PowerShell & Windows pwsh)
        try {
            Add-Type -AssemblyName System.Drawing -ErrorAction Stop
            $bitmap = [System.Drawing.Image]::FromFile($Src)
            try {
                $bitmap.Save($Dst, [System.Drawing.Imaging.ImageFormat]::Png)
                return
            } finally {
                $bitmap.Dispose()
            }
        } catch {
            # Fall through to external tools on non-Windows or unsupported formats (e.g. WebP)
        }

        # 2. Fallback converters if installed (macOS sips, ImageMagick, ffmpeg)
        $sips = Find-Cli 'sips'
        if ($null -ne $sips) {
            $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            $null | & $sips.Source -s format png $Src --out $Dst *> $null
            $code = $LASTEXITCODE
            $ErrorActionPreference = $prev
            if ($code -eq 0 -and (Test-Path -LiteralPath $Dst)) { return }
        }

        $magick = Find-Cli 'magick'
        if ($null -ne $magick) {
            $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            $null | & $magick.Source $Src $Dst *> $null
            $code = $LASTEXITCODE
            $ErrorActionPreference = $prev
            if ($code -eq 0 -and (Test-Path -LiteralPath $Dst)) { return }
        }

        $ffmpeg = Find-Cli 'ffmpeg'
        if ($null -ne $ffmpeg) {
            $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            $null | & $ffmpeg.Source -y -loglevel error -i $Src $Dst *> $null
            $code = $LASTEXITCODE
            $ErrorActionPreference = $prev
            if ($code -eq 0 -and (Test-Path -LiteralPath $Dst)) { return }
        }
    }

    Copy-Item -LiteralPath $Src -Destination $Dst -Force
}

function Invoke-CliLogged([string]$ExePath, [string[]]$CliArgs, [string]$LogPath) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        # Piping $null closes stdin immediately (EOF), preventing codex/agy from blocking on stdin.
        $output = $null | & $ExePath @CliArgs 2>&1
        $exitCode = $LASTEXITCODE
        $lines = @()
        foreach ($item in $output) {
            if ($null -ne $item) {
                $lines += $item.ToString()
            }
        }
        [System.IO.File]::WriteAllLines($LogPath, [string[]]$lines, (New-Object System.Text.UTF8Encoding($false)))
        return $exitCode
    } finally {
        $ErrorActionPreference = $prev
    }
}

function Show-LogTail([string]$LogPath) {
    if (Test-Path -LiteralPath $LogPath) {
        $tail = Get-Content -LiteralPath $LogPath -Tail 30 -ErrorAction SilentlyContinue
        foreach ($line in $tail) {
            Write-Err $line
        }
    }
    Write-Err "(full log: $LogPath)"
}

function Find-NewestImage([string]$Dir, [bool]$ExcludeRefs) {
    $exts = @('.png', '.jpg', '.jpeg', '.webp')
    $files = Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue | Where-Object {
        $extOk = $exts -contains $_.Extension.ToLowerInvariant()
        $notEmpty = $_.Length -gt 0
        $notRef = (-not $ExcludeRefs) -or (-not $_.Name.StartsWith('ref-'))
        $extOk -and $notEmpty -and $notRef
    } | Sort-Object LastWriteTimeUtc -Descending
    $first = $files | Select-Object -First 1
    if ($null -ne $first) { return $first.FullName }
    return $null
}

function New-TempWorkdir {
    $base = [System.IO.Path]::GetTempPath()
    $suffix = [System.Guid]::NewGuid().ToString('N').Substring(0, 8)
    $dir = Join-Path $base "image-gen.$suffix"
    $null = New-Item -ItemType Directory -Path $dir -Force
    return $dir
}

# Parse arguments (accepts both --flag and -Flag styles, in any order)
$positional = New-Object System.Collections.Generic.List[string]
$refs = New-Object System.Collections.Generic.List[string]
$provider = ''
$size = ''

$i = 0
while ($i -lt $args.Count) {
    $arg = [string]$args[$i]
    $lower = $arg.ToLowerInvariant()

    if ($lower -eq '-h' -or $lower -eq '--help' -or $lower -eq '-help') {
        Show-Usage
        exit 0
    } elseif ($lower -eq '--provider' -or $lower -eq '-provider') {
        if ($i + 1 -ge $args.Count) {
            Write-Err 'image-gen: --provider needs a value (gemini or gpt)'
            exit 2
        }
        $provider = [string]$args[$i + 1]
        $i += 2
    } elseif ($lower.StartsWith('--provider=')) {
        $provider = $arg.Substring(11)
        $i += 1
    } elseif ($lower -eq '--size' -or $lower -eq '-size') {
        if ($i + 1 -ge $args.Count) {
            Write-Err 'image-gen: --size needs a WxH value'
            exit 2
        }
        $size = [string]$args[$i + 1]
        $i += 2
    } elseif ($lower.StartsWith('--size=')) {
        $size = $arg.Substring(7)
        $i += 1
    } elseif ($lower -eq '--ref' -or $lower -eq '-ref') {
        if ($i + 1 -ge $args.Count) {
            Write-Err 'image-gen: --ref needs an image path'
            exit 2
        }
        $refPath = [string]$args[$i + 1]
        if (-not (Test-Path -LiteralPath $refPath -PathType Leaf)) {
            Write-Err "image-gen: reference image not found: $refPath"
            exit 2
        }
        $refs.Add((Resolve-Path -LiteralPath $refPath).ProviderPath)
        $i += 2
    } elseif ($lower.StartsWith('--ref=')) {
        $refPath = $arg.Substring(6)
        if (-not (Test-Path -LiteralPath $refPath -PathType Leaf)) {
            Write-Err "image-gen: reference image not found: $refPath"
            exit 2
        }
        $refs.Add((Resolve-Path -LiteralPath $refPath).ProviderPath)
        $i += 1
    } elseif ($arg -eq '--') {
        $i += 1
        while ($i -lt $args.Count) {
            $positional.Add([string]$args[$i])
            $i += 1
        }
    } elseif ($arg.StartsWith('-')) {
        Write-Err "image-gen: unknown arg: $arg"
        Show-Usage
        exit 2
    } else {
        $positional.Add($arg)
        $i += 1
    }
}

if ($positional.Count -ne 2) {
    Show-Usage
    exit 2
}

$prompt = $positional[0]
$outRaw = $positional[1]

# Resolve provider: CLI flag > $env:IMAGE_PROVIDER > ../provider > auto-detect
$skillDir = Split-Path -Parent $PSScriptRoot
$providerFile = Join-Path $skillDir 'provider'

if ([string]::IsNullOrWhiteSpace($provider) -and -not [string]::IsNullOrWhiteSpace($env:IMAGE_PROVIDER)) {
    $provider = $env:IMAGE_PROVIDER
}
if ([string]::IsNullOrWhiteSpace($provider) -and (Test-Path -LiteralPath $providerFile -PathType Leaf)) {
    foreach ($line in (Get-Content -LiteralPath $providerFile)) {
        $trimmed = $line.Trim()
        if ($trimmed.Length -gt 0 -and -not $trimmed.StartsWith('#')) {
            $provider = $trimmed
            break
        }
    }
}
if ([string]::IsNullOrWhiteSpace($provider)) {
    $hasAgy = $null -ne (Find-Cli 'agy')
    $hasCodex = $null -ne (Find-Cli 'codex')
    if ($hasAgy -and -not $hasCodex) {
        $provider = 'gemini'
    } elseif ($hasCodex) {
        $provider = 'gpt'
    } else {
        Write-Err "image-gen: neither 'agy' nor 'codex' CLI found on PATH."
        Write-Err "  Gemini (Nano Banana): install Antigravity CLI ('agy') and run 'agy login'"
        Write-Err "  GPT Image:            install Codex CLI ('npm install -g @openai/codex') and run 'codex login'"
        exit 127
    }
}

$normalized = Normalize-Provider $provider
if ($null -eq $normalized) {
    Write-Err "image-gen: unknown provider '$provider' (expected: gemini or gpt)"
    exit 2
}
$provider = $normalized

# Validate output parent directory
$outParent = Split-Path -Parent $outRaw
if ([string]::IsNullOrEmpty($outParent)) {
    $outParent = (Get-Location).ProviderPath
}
if (-not (Test-Path -LiteralPath $outParent -PathType Container)) {
    Write-Err "image-gen: output dir does not exist: $outParent"
    exit 2
}
$outDir = (Resolve-Path -LiteralPath $outParent).ProviderPath
$out = Join-Path $outDir (Split-Path -Leaf $outRaw)

function Invoke-Gemini {
    $agy = Find-Cli 'agy'
    if ($null -eq $agy) {
        Write-Err "image-gen: agy CLI not found on PATH. Install Google Antigravity CLI and run 'agy login'."
        exit 127
    }

    $workdir = New-TempWorkdir
    $log = "$workdir.log"

    $sizeLine = ''
    if (-not [string]::IsNullOrWhiteSpace($size)) {
        $sizeLine = "`nSIZE / ASPECT RATIO: $(Format-SizeHint $size)"
    }

    $refLine = ''
    if ($refs.Count -gt 0) {
        $refLine = "`nREFERENCES ($($refs.Count) file(s), in order — pass every path below to image-generator as input reference images and follow the PROMPT for what to take from each; do not copy unwanted text or backgrounds):"
        $idx = 1
        foreach ($ref in $refs) {
            $ext = [System.IO.Path]::GetExtension($ref)
            if ([string]::IsNullOrEmpty($ext)) { $ext = '.png' }
            $staged = Join-Path $workdir "ref-${idx}${ext}"
            Copy-Item -LiteralPath $ref -Destination $staged -Force
            $refLine += "`n- Reference ${idx}: ${staged}"
            $idx += 1
        }
    }

    $outInWorkdir = Join-Path $workdir 'out.png'
    $fullPrompt = @"
Use your image-generator subagent (TypeName: image-generator, powered by Nano Banana) to generate an image.

PROMPT: ${prompt}${sizeLine}${refLine}

Requirements:
- You MUST invoke the image-generator subagent.
- Do NOT write a Python script, SVG, HTML, or shell out to curl to fabricate an image.
- Once image-generator returns the saved image path, copy it to ${outInWorkdir} (do not modify or overwrite any ref-* file).
- Reply with only the path ${outInWorkdir}, nothing else.
"@

    $timeout = if (-not [string]::IsNullOrWhiteSpace($env:IMAGE_BRIDGE_TIMEOUT)) { $env:IMAGE_BRIDGE_TIMEOUT } else { '360s' }
    $cliArgs = @(
        '--dangerously-skip-permissions',
        '--disable-slash-commands',
        '--effort', 'low',
        '--print-timeout', $timeout,
        '-p', $fullPrompt
    )

    Push-Location -LiteralPath $workdir
    try {
        $exitCode = Invoke-CliLogged -ExePath $agy.Source -CliArgs $cliArgs -LogPath $log
    } finally {
        Pop-Location
    }

    if ($exitCode -ne 0) {
        Write-Err 'image-gen (gemini): agy failed. Last 30 lines of log:'
        Show-LogTail $log
        exit 1
    }

    $img = $null
    if ((Test-Path -LiteralPath $outInWorkdir -PathType Leaf) -and ((Get-Item -LiteralPath $outInWorkdir).Length -gt 0)) {
        $img = $outInWorkdir
    } else {
        $img = Find-NewestImage -Dir $workdir -ExcludeRefs $true
    }

    if ($null -eq $img -and (Test-Path -LiteralPath $log)) {
        # Fallback 2: check if agy reported an image path outside $workdir (Windows or Unix path)
        $logText = Get-Content -LiteralPath $log -Raw -ErrorAction SilentlyContinue
        if ($null -ne $logText) {
            $pattern = '(?:[A-Za-z]:[\\/][^"''\r\n<>|*?\s]+|/[A-Za-z0-9._/@+-]+)\.(?:png|jpg|jpeg|webp)'
            $matches = [regex]::Matches($logText, $pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            for ($m = $matches.Count - 1; $m -ge 0; $m--) {
                $candidate = $matches[$m].Value
                if ($candidate -notmatch '[\\/]ref-[0-9]+\.' -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
                    if ((Get-Item -LiteralPath $candidate).Length -gt 0) {
                        $img = $candidate
                        break
                    }
                }
            }
        }
    }

    if ($null -eq $img) {
        Write-Err "image-gen (gemini): agy finished but produced no image in $workdir. Last 30 lines of log:"
        Show-LogTail $log
        exit 1
    }

    Copy-AsOutput -Src $img -Dst $out
    Remove-Item -LiteralPath $workdir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $log -Force -ErrorAction SilentlyContinue
    Write-Output $out
}

function Invoke-Gpt {
    $codex = Find-Cli 'codex'
    if ($null -eq $codex) {
        Write-Err "image-gen: codex CLI not found on PATH. Install it ('npm install -g @openai/codex') and run 'codex login'."
        exit 127
    }

    foreach ($ref in $refs) {
        if ($ref.Contains(',')) {
            Write-Err "image-gen (gpt): reference image path must not contain a comma: $ref"
            exit 2
        }
    }

    $workdir = New-TempWorkdir
    $log = "$workdir.log"

    $sizeLine = ''
    if (-not [string]::IsNullOrWhiteSpace($size)) {
        $sizeLine = "`nSIZE: ${size}"
    }

    $refLine = ''
    $cliArgs = New-Object System.Collections.Generic.List[string]
    foreach ($a in @('exec', '--skip-git-repo-check', '-s', 'workspace-write', '-C', $workdir)) {
        $cliArgs.Add($a)
    }

    if ($refs.Count -gt 0) {
        $refLine = "`nREFERENCES: $($refs.Count) reference image(s) are attached to this message, in the order given. Pass them to the image_generation tool as input images and use them exactly as the PROMPT describes. Do not copy text or lettering from them unless the PROMPT asks for it."
        foreach ($ref in $refs) {
            $cliArgs.Add("--image=$ref")
        }
        $cliArgs.Add('--')
    }

    $fullPrompt = @"
Use your image_generation tool to create an image.

PROMPT: ${prompt}${sizeLine}${refLine}

Requirements:
- You MUST call the image_generation tool.
- Do NOT write a Python script, shell out to curl, or fabricate a PNG any other way.
- After the tool produces the image, save the PNG as out.png in your current working directory. Use the relative path out.png, not an absolute path.
- Reply with only the file name of the saved PNG, nothing else.
"@
    $cliArgs.Add($fullPrompt)

    $exitCode = Invoke-CliLogged -ExePath $codex.Source -CliArgs $cliArgs.ToArray() -LogPath $log
    if ($exitCode -ne 0) {
        Write-Err 'image-gen (gpt): codex exec failed. Last 30 lines of log:'
        Show-LogTail $log
        exit 1
    }

    $outInWorkdir = Join-Path $workdir 'out.png'
    $img = $null
    if ((Test-Path -LiteralPath $outInWorkdir -PathType Leaf) -and ((Get-Item -LiteralPath $outInWorkdir).Length -gt 0)) {
        $img = $outInWorkdir
    } else {
        $img = Find-NewestImage -Dir $workdir -ExcludeRefs $false
    }

    if ($null -eq $img) {
        Write-Err "image-gen (gpt): codex finished but produced no PNG in $workdir. Last 30 lines of log:"
        Show-LogTail $log
        exit 1
    }

    Copy-AsOutput -Src $img -Dst $out
    Remove-Item -LiteralPath $workdir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $log -Force -ErrorAction SilentlyContinue
    Write-Output $out
}

if ($provider -eq 'gemini') {
    Invoke-Gemini
} else {
    Invoke-Gpt
}
