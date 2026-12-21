#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Position=0)][ValidateSet('build','install','release')][string]$Action = 'build',
    [Parameter(Position=1)][ValidateSet('beta','rc','stable')][string]$Stage,
    [ValidatePattern('^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$')][string]$Target,
    [int]$BuildNumber,
    [ValidatePattern('^v[0-9]+[.][0-9]+[.][0-9]+(-(beta|rc)[.][0-9]+)?$')][string]$FromTag,
    [switch]$Showcase,
    [switch]$Plan
)
$ErrorActionPreference = 'Stop'
function Invoke-Checked([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with $LASTEXITCODE" }
}

$lock = $null
Push-Location $PSScriptRoot
try {
    $release = $Action -eq 'release'
    if ($Stage) { $Stage = $Stage.ToLowerInvariant() }
    if ($FromTag -and ($Target -or $PSBoundParameters.ContainsKey('BuildNumber'))) {
        throw 'With -FromTag the target and build number come from pubspec.yaml.'
    }
    if ($release -and (!$Stage -or $Showcase)) { throw 'Specify release beta, rc or stable without -Showcase.' }
    if (!$release -and $Stage) { throw 'Stage is only valid for release.' }
    $manifest = Get-Content -Raw flutter/pubspec.yaml
    if ($FromTag) {
        if (!$release) { throw '-FromTag requires release.' }
        if ($manifest -notmatch '(?m)^version: ([^+]+)\+(\d+)\s*$') { throw 'Invalid release manifest.' }
        $prepared = $Matches[1]
        $BuildNumber = [int]$Matches[2]
        $Target = $prepared.Split('-')[0]
        $manifest = (Invoke-Checked git @('show', "$FromTag^{}:flutter/pubspec.yaml")) -join [Environment]::NewLine
    }
    if ($manifest -notmatch '(?m)^version: (\d+\.\d+\.\d+)(?:-(beta|rc)\.(\d+))?\+(\d+)\s*$') { throw 'Invalid public version in pubspec.yaml' }
    $base = $Matches[1]
    $phase = $Matches[2]
    $sequence = [int]$Matches[3]
    $floor = [int]$Matches[4]
    $previous = if ($phase) { "$base-$phase.$sequence" } else { $base }
    if ($FromTag -and "v$previous" -cne $FromTag) { throw 'Previous tag does not match its manifest.' }
    if (!$Target) {
        $Target = $base
        if (!$phase) {
            $v = [version]$base
            $Target = "$($v.Major).$($v.Minor).$($v.Build + 1)"
        }
    }
    if ([version]$Target -lt [version]$base -or ($Target -eq $base -and !$phase)) { throw 'Choose a newer target.' }
    if ($Target -ne $base) { $phase = $null }
    if ($Stage -eq 'beta' -and $phase -eq 'rc') { throw 'An RC cannot go back to beta on the same target.' }
    $state = Join-Path $PSScriptRoot '.work/version'
    if (!$Plan) {
        New-Item -ItemType Directory -Force $state | Out-Null
        $lock = [IO.File]::Open("$state/lock", 'OpenOrCreate', 'ReadWrite', 'None')
    }
    $counter = "$state/last-build"
    if (Test-Path $counter) { $floor = [Math]::Max($floor, [int](Get-Content -Raw $counter)) }
    if (!$FromTag -and !$PSBoundParameters.ContainsKey('BuildNumber')) { $BuildNumber = $floor + 1 }
    if ($BuildNumber -le $floor -or $BuildNumber -gt 2099996000) { throw "Build number must exceed $floor and fit Android versionCode." }
    if ($release) {
        $next = if ($Stage -eq $phase) { $sequence + 1 } else { 1 }
        $name = if ($Stage -eq 'stable') { $Target } else { "$Target-$Stage.$next" }
    } elseif ($phase) {
        $name = "$previous.dev.$BuildNumber"
    } else {
        $name = "$Target-0.dev.$BuildNumber"
    }
    $package = 'me.invefa.redesk'
    $prefix = 'ReDesk'
    if ($Showcase) { $package += '.showcase'; $prefix += '-Showcase' }
    $targets = @([pscustomobject]@{Abi='arm64-v8a'; Platform='android-arm64'; Suffix='arm64'; Offset=2000})
    if ($release) {
        $targets += [pscustomobject]@{Abi='x86_64'; Platform='android-x64'; Suffix='x86_64'; Offset=4000}
    }
    foreach ($targetAbi in $targets) {
        $file = "$prefix-$name-$($targetAbi.Suffix).apk"
        $targetAbi | Add-Member -NotePropertyName Output -NotePropertyValue (Join-Path $PSScriptRoot "build/$file")
        Write-Output "$previous -> $name+$BuildNumber | $package | versionCode=$($targetAbi.Offset + $BuildNumber) | $file"
        if (!$Plan -and (Test-Path $targetAbi.Output)) { throw "Already built: $file. Archive it before rebuilding." }
    }
    if ($FromTag -and $name -cne $prepared) { throw "Expected $name, found $prepared." }
    if ($Plan) { return }
    if ($release -and !$FromTag) {
        throw "Prepare version: $name+$BuildNumber and CHANGELOG.md, commit, then run ./redesk.ps1 release $Stage -FromTag v$previous"
    }
    $commit = Invoke-Checked git @('rev-parse','--short=10','HEAD')
    $changes = Invoke-Checked git @('status','--porcelain','--untracked-files=normal','--','.',':(exclude)flutter/android/build')
    if ($changes) {
        if ($release) { throw 'Commit changes before packaging a public build.' }
        $commit += '-dirty'
    }
    if ($release) {
        $tag = "v$previous"
        Invoke-Checked git @('merge-base','--is-ancestor',$tag,'HEAD')
        $history = Invoke-Checked git @('log','--format=- %s (%h)',"$tag..HEAD")
        if (!$history) { throw 'No changes since the previous release.' }
        if (Invoke-Checked git @('tag','--list',"v$name")) { throw 'Target tag already exists.' }
    }
    $props = if (Test-Path flutter/android/local.properties) { ConvertFrom-StringData (Get-Content -Raw flutter/android/local.properties) } else { @{} }
    $sdk = $env:ANDROID_HOME ?? $env:ANDROID_SDK_ROOT ?? $props['sdk.dir']
    $flutter = if ($props['flutter.sdk']) { Join-Path $props['flutter.sdk'] 'bin/flutter.bat' } else { 'flutter' }
    $tools = Get-ChildItem "$sdk/build-tools" -Directory | Where-Object Name -Match '^\d+\.\d+\.\d+$' |
        Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1 -ExpandProperty FullName
    if (!$tools) { throw 'Missing Android build-tools.' }
    $time = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
    $options = @('build','apk','--release','--no-pub','--split-per-abi','--target-platform',($targets.Platform -join ','),
        "--build-name=$name", "--build-number=$BuildNumber", "--dart-define=REDESK_BUILD=$BuildNumber",
        "--dart-define=REDESK_COMMIT=$commit", "--dart-define=REDESK_TIME=$time")
    if ($Showcase) { $options += @('-t','lib/showcase.dart') }
    Push-Location flutter
    try { Invoke-Checked $flutter $options } finally { Pop-Location }
    foreach ($targetAbi in $targets) {
        $abi = $targetAbi.Abi
        $apk = "flutter/build/app/outputs/flutter-apk/app-$abi-release.apk"
        $targetAbi | Add-Member -NotePropertyName Source -NotePropertyValue (Resolve-Path $apk).Path
        $code = $targetAbi.Offset + $BuildNumber
        Invoke-Checked "$tools/apksigner.bat" @('verify',$apk) | Out-Null
        $info = Invoke-Checked "$tools/aapt.exe" @('dump','badging',$apk)
        if (!$info[0].StartsWith("package: name='$package' versionCode='$code' versionName='$name'")) { throw $info[0] }
        if (!(($info -match '^native-code:') -match $abi)) { throw "Missing ABI: $abi" }
        if ($Showcase -and ($info -match 'android.permission.INTERNET')) { throw 'Showcase requires offline manifest.' }
        $zip = [IO.Compression.ZipFile]::OpenRead($targetAbi.Source)
        try {
            foreach ($lib in 'librustdesk.so','libredesk_control.so','libc++_shared.so','libflutter.so','libapp.so') {
                if (!$zip.GetEntry("lib/$abi/$lib")) { throw "Missing library: $abi/$lib" }
            }
        } finally { $zip.Dispose() }
    }
    if ($release) {
        $head = Invoke-Checked git @('rev-parse','--short=10','HEAD')
        if ($head -ne $commit -or (Invoke-Checked git @('status','--porcelain','--','.',':(exclude)flutter/android/build'))) {
            throw 'Source changed during packaging.'
        }
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $BuildNumber | Set-Content "$counter.tmp"
    Move-Item -Force -LiteralPath "$counter.tmp" -Destination $counter
    $sums = foreach ($targetAbi in $targets) {
        $output = $targetAbi.Output
        [IO.File]::Copy($targetAbi.Source, $output)
        $digest = (Get-FileHash -Algorithm SHA256 $output).Hash.ToLowerInvariant()
        $line = "$digest  $([IO.Path]::GetFileName($output))"
        $line | Set-Content "$output.sha256"
        $line
    }
    Write-Output "$commit | $time"
    Write-Output $sums
    if ($release) {
        $changelog = Get-Content -Raw CHANGELOG.md
        $section = $changelog -split '(?m)^## ' | Where-Object { $_.StartsWith("[$name]") } | Select-Object -First 1
        $notes = ($section -split '\r?\n' | Where-Object { $_.StartsWith('- ') }) -join [Environment]::NewLine
        $english = Get-Content -Raw CHANGELOG.en.md
        $englishSection = $english -split '(?m)^## ' | Where-Object { $_.StartsWith("[$name]") } | Select-Object -First 1
        $translation = ($englishSection -split '\r?\n' | Where-Object { $_.StartsWith('- ') }) -join [Environment]::NewLine
        if ($translation) { $notes = @($notes, '<!-- en -->', $translation) -join [Environment]::NewLine }
        $assets = foreach ($targetAbi in $targets) {
            $item = Get-Item $targetAbi.Output
            @{ name = $item.Name; size = $item.Length; digest = 'sha256:' + (Get-FileHash $item.FullName).Hash.ToLowerInvariant() }
        }
        @{ tag_name = "v$name"; prerelease = ($Stage -ne 'stable'); body = $notes; assets = @($assets) } |
            ConvertTo-Json -Depth 4 | Set-Content build/release.json -Encoding utf8NoBOM
        @("# ReDesk $name", '', $notes, '', "Source: $commit", "Build: $BuildNumber", 'SHA-256', $sums, '', $history) |
            Set-Content "build/release-$name.md"
        Write-Output "Review build/release-$name.md and tag $commit as v$name after acceptance."
    }
    if ($Action -eq 'install') { Invoke-Checked adb @('install','-r',$output) }
} finally {
    if ($lock) { $lock.Dispose() }
    Pop-Location
}
