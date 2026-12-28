param(
    [Parameter(Mandatory=$true)][ValidateSet('Check','Prepare','Stage','Install')][string]$Mode,
    [string]$Request,
    [int]$ParentId = 0
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$utf8 = New-Object Text.UTF8Encoding($false)

function Write-JsonFile($path, $value) {
    $text = ConvertTo-Json -InputObject $value -Depth 8 -Compress
    [IO.File]::WriteAllText($path + '.tmp', $text, $utf8)
    Move-Item -LiteralPath ($path + '.tmp') -Destination $path -Force
}
function Result($value) { [Console]::Out.WriteLine((ConvertTo-Json -InputObject $value -Depth 8 -Compress)) }
function File-Hash($path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($path)
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
    finally { $stream.Dispose(); $sha.Dispose() }
}
function Full-Path($path) { return [IO.Path]::GetFullPath($path).TrimEnd('\','/') }
function Inside($path, $root) { return $path.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) }
function Safe-Relative($name) {
    $name = $name.Replace('\','/').TrimEnd('/')
    if (!$name -or $name.StartsWith('/') -or $name.Contains(':')) { throw 'Invalid archive path.' }
    foreach ($part in $name.Split('/')) {
        if (!$part -or $part -eq '.' -or $part -eq '..' -or $part.EndsWith('.') -or $part.EndsWith(' ') -or
            $part.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $part -match '^(CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])(\.|$)') {
            throw 'Invalid archive path.'
        }
    }
    return $name
}
function Engine-File($name) {
    # User mods, ROMs, renders, saves and local configuration never enter the install plan.
    $name = $name.ToLowerInvariant()
    if ($name -match '\.(z64|n64|v64|rom|sav|srm)$' -or $name.StartsWith('assets/64funkin/')) { return $false }
    return $name -eq 'jasperengine.exe' -or $name -eq 'ffmpeg.exe' -or
        $name.StartsWith('assets/') -or $name.StartsWith('plugins/') -or
        ($name.IndexOf('/') -lt 0 -and ($name.EndsWith('.dll') -or $name.EndsWith('.ndll')))
}
function No-Reparse($path, $root) {
    $current = $path
    while ($current -and ($current -eq $root -or (Inside $current $root))) {
        if (Test-Path -LiteralPath $current) {
            if ((Get-Item -LiteralPath $current -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Update destination contains a linked folder or file.' }
        }
        $current = [IO.Path]::GetDirectoryName($current)
    }
}

try {
    if ($Mode -eq 'Check') {
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/Vs-Jasper/fnf-jasperengine/releases/latest' -Headers @{'User-Agent'='JASPER-Engine-Updater';'Accept'='application/vnd.github+json'} -TimeoutSec 25
        if ($release.draft -or $release.prerelease) { throw 'No stable release is available.' }
        $assets = @($release.assets | Where-Object { $_.name -match '\.zip$' -and $_.name -notmatch '(linux|macos|darwin|source|win32|x86[._-])' })
        $asset = $assets | Where-Object { $_.name -match '(windows|win64)' } | Select-Object -First 1
        if (!$asset) { $asset = $assets | Where-Object { $_.name -eq 'jasperengine_RELEASE.zip' } | Select-Object -First 1 }
        Result @{ok=$true;version=$release.tag_name;page=$release.html_url;url=$asset.browser_download_url;size=$asset.size;digest=$asset.digest}
        exit 0
    }
    $requestPath = Full-Path $Request
    $work = Full-Path ([IO.Path]::GetDirectoryName($requestPath))
    if ([IO.Path]::GetFileName($work) -notmatch '^jasper-update-[a-f0-9]+$' -or
        !(Inside $work (Full-Path ([IO.Path]::GetTempPath())))) { throw 'Invalid update staging directory.' }
    No-Reparse $work (Full-Path ([IO.Path]::GetTempPath()))
    $config = Get-Content -LiteralPath $requestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $payload = Join-Path $work 'payload'
    if ($Mode -eq 'Prepare' -or $Mode -eq 'Stage') {
        if ($Mode -eq 'Prepare') {
            $uri = [Uri]$config.url
            if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'github.com' -or
                $uri.AbsolutePath -notmatch '^/Vs-Jasper/fnf-jasperengine/releases/download/[^/]+/[^/]+\.zip$') { throw 'The download is not an official JASPER release asset.' }
            if ($config.digest -notmatch '^sha256:[a-fA-F0-9]{64}$') { throw 'This release has no SHA-256 checksum. Use the release page to update manually.' }
            if ($config.size -le 0 -or $config.size -gt 4GB) { throw 'Invalid release archive size.' }
            $archive = Join-Path $work 'release.zip'
            Add-Type -AssemblyName System.Net.Http
            $client = New-Object Net.Http.HttpClient
            $client.Timeout = [TimeSpan]::FromMinutes(30)
            $client.DefaultRequestHeaders.UserAgent.ParseAdd('JASPER-Engine-Updater')
            $response = $null; $inputStream = $null; $outputStream = $null
            try {
                $response = $client.GetAsync($uri, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
                $response.EnsureSuccessStatusCode() | Out-Null
                $inputStream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
                $outputStream = [IO.File]::Create($archive)
                $buffer = New-Object byte[] 131072
                [long]$total = 0; $timer = [Diagnostics.Stopwatch]::StartNew(); $last = -1000
                while (($count = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    if (Test-Path -LiteralPath (Join-Path $work 'cancel')) { throw 'Update cancelled.' }
                    $total += $count
                    if ($total -gt $config.size) { throw 'Release download size does not match.' }
                    $outputStream.Write($buffer, 0, $count)
                    if ($timer.ElapsedMilliseconds - $last -ge 500) {
                        Write-JsonFile (Join-Path $work 'progress.json') @{bytes=$total;total=$config.size}
                        $last = $timer.ElapsedMilliseconds
                    }
                }
                if ($total -ne $config.size) { throw 'Release download was incomplete.' }
            } finally {
                if ($outputStream) { $outputStream.Dispose() }; if ($inputStream) { $inputStream.Dispose() }
                if ($response) { $response.Dispose() }; $client.Dispose()
            }
        } else { $archive = Full-Path $config.archive }
        if ($config.digest -notmatch '^sha256:[a-fA-F0-9]{64}$' -or
            (File-Hash $archive) -ne $config.digest.Substring(7)) { throw 'Release checksum verification failed.' }
        Write-JsonFile (Join-Path $work 'progress.json') @{phase='Verifying and preparing update...'}
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($archive)
        try {
            if ($zip.Entries.Count -gt 100000) { throw 'Too many archive entries.' }
            $seen = @{}; $exeEntries = @(); [long]$expanded = 0
            foreach ($entry in $zip.Entries) {
                $name = Safe-Relative $entry.FullName
                if ($seen.ContainsKey($name)) { throw 'Duplicate archive path.' }; $seen[$name] = $true
                if ((($entry.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000) { throw 'Archive links are not supported.' }
                $expanded += $entry.Length
                if ($expanded -gt 8GB -or $entry.Length -gt 2GB) { throw 'Release archive is too large.' }
                if ($name -match '(^|/)JasperEngine\.exe$') { $exeEntries += $entry }
            }
            if ($exeEntries.Count -ne 1) { throw 'The archive must contain one JasperEngine.exe.' }
            $exeName = $exeEntries[0].FullName.Replace('\','/')
            $prefix = $exeName.Substring(0, $exeName.Length - 'JasperEngine.exe'.Length)
            New-Item -ItemType Directory -Path $payload -Force | Out-Null
            $plan = @()
            foreach ($entry in $zip.Entries) {
                if (Test-Path -LiteralPath (Join-Path $work 'cancel')) { throw 'Update cancelled.' }
                $name = $entry.FullName.Replace('\','/')
                if ($name.EndsWith('/') -or !$name.StartsWith($prefix, [StringComparison]::Ordinal)) { continue }
                $relative = $name.Substring($prefix.Length)
                if (!(Engine-File $relative)) { continue }
                $dest = Full-Path (Join-Path $payload $relative)
                if (!(Inside $dest $payload)) { throw 'Invalid extraction destination.' }
                [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)) | Out-Null
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $false)
                $plan += @{path=$relative;hash=(File-Hash $dest)}
            }
            if (!(Test-Path -LiteralPath (Join-Path $payload 'assets')) -or !(Test-Path -LiteralPath (Join-Path $payload 'lime.ndll'))) { throw 'This ZIP does not contain a complete Windows build.' }
            $stream = [IO.File]::OpenRead((Join-Path $payload 'JasperEngine.exe'))
            try { if ($stream.ReadByte() -ne 77 -or $stream.ReadByte() -ne 90) { throw 'Invalid Windows executable.' } } finally { $stream.Dispose() }
            Write-JsonFile (Join-Path $work 'manifest.json') @{version=$config.version;files=@($plan)}
        } finally { $zip.Dispose() }
        if ($Mode -eq 'Prepare') { Remove-Item -LiteralPath $archive -Force }
        Result @{ok=$true;ready=$true}
        exit 0
    }

    # This process is launched separately, then waits for the old game to close.
    $target = Full-Path $config.target
    if ($target -eq [IO.Path]::GetPathRoot($target).TrimEnd('\') -or (Inside $work $target) -or (Inside $target $work) -or
        !(Test-Path -LiteralPath (Join-Path $target 'JasperEngine.exe'))) { throw 'Invalid game installation directory.' }
    No-Reparse $target ([IO.Path]::GetPathRoot($target).TrimEnd('\'))
    $parent = $null
    if ($ParentId -gt 0) { $parent = Get-Process -Id $ParentId -ErrorAction SilentlyContinue }
    if ($parent) {
        if ((Full-Path $parent.Path) -ne (Full-Path (Join-Path $target 'JasperEngine.exe'))) { throw 'The running game does not match this installation.' }
        [IO.File]::WriteAllText((Join-Path $work 'installer-started'), 'ready', $utf8)
        if (!$parent.WaitForExit(60000)) { throw 'JASPER did not close in time. No files were changed.' }
    }
    $manifest = Get-Content -LiteralPath (Join-Path $work 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $files = @($manifest.files | Sort-Object @{Expression={if ($_.path -ieq 'JasperEngine.exe') {1} else {0}}})
    if ($files.Count -eq 0) { throw 'The update has no files.' }
    foreach ($file in $files) {
        $relative = Safe-Relative $file.path
        if (!(Engine-File $relative)) { throw 'The update contains a protected file.' }
        $src = Full-Path (Join-Path $payload $relative); $dest = Full-Path (Join-Path $target $relative)
        if (!(Inside $src $payload) -or !(Inside $dest $target)) { throw 'Invalid update path.' }
        No-Reparse $src $work; No-Reparse $dest $target
        if ((File-Hash $src) -ne $file.hash) { throw 'Staged file verification failed.' }
    }
    $backup = Join-Path $work 'backup'; $changed = @()
    try {
        foreach ($file in $files) {
            $dest = Join-Path $target $file.path; $src = Join-Path $payload $file.path
            $saved = Join-Path $backup $file.path; $exists = Test-Path -LiteralPath $dest
            if ($exists) {
                [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($saved)) | Out-Null
                Copy-Item -LiteralPath $dest -Destination $saved -Force
            }
            $changed += @{dest=$dest;saved=$saved;existed=$exists}
            [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)) | Out-Null
            Copy-Item -LiteralPath $src -Destination $dest -Force
        }
    } catch {
        $failure = $_
        [array]::Reverse($changed)
        foreach ($file in $changed) {
            if ($file.existed) { Copy-Item -LiteralPath $file.saved -Destination $file.dest -Force }
            elseif (Test-Path -LiteralPath $file.dest -PathType Leaf) { Remove-Item -LiteralPath $file.dest -Force }
        }
        throw "Installation failed; the previous files were restored. $failure"
    }
    Write-JsonFile (Join-Path $work 'result.json') @{ok=$true;version=$manifest.version}
    Start-Process -FilePath (Join-Path $target 'JasperEngine.exe') -WorkingDirectory $target -WindowStyle Normal | Out-Null
    # Only our checked, dedicated temp directory is removed after a successful restart.
    if ((Inside $work (Full-Path ([IO.Path]::GetTempPath()))) -and [IO.Path]::GetFileName($work) -match '^jasper-update-[a-f0-9]+$') {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
} catch {
    $message = $_.Exception.Message
    if ($Mode -eq 'Install' -and $work) {
        Write-JsonFile (Join-Path $work 'result.json') @{ok=$false;error=$message}
        Add-Type -AssemblyName System.Windows.Forms
        [Windows.Forms.MessageBox]::Show("$message`n`nDetails: $work", 'JASPER update could not finish') | Out-Null
    }
    Result @{ok=$false;error=$message}
    exit 1
}
