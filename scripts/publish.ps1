$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$version = (Get-Content -Raw (Join-Path $root 'dist/version.txt')).Trim()
$package = Join-Path $root "dist/syspulse_${version}_amd64.deb"
$sha256 = (Get-FileHash -Algorithm SHA256 $package).Hash.ToLowerInvariant()
$origin = "http://$env:NEXUS_HOST/repository/syspulse/"
$credential = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("${env:NEXUS_USER}:${env:NEXUS_PASSWORD}"))
$headers = @{Authorization = "Basic $credential"}
$metadata = 'dists/stable'
function Read-Repository([string]$Path) {
    Invoke-WebRequest -Uri "$origin$Path" -Headers $headers -UseBasicParsing -TimeoutSec 10
}

$response = Invoke-WebRequest -Uri $origin -Headers $headers -Method Post -InFile $package `
    -ContentType 'multipart/form-data' -UseBasicParsing -TimeoutSec 45
Write-Host "POST hosted APT syspulse: HTTP $($response.StatusCode)"

for ($attempt = 0; $attempt -lt 12; $attempt++) {
    try {
        $release = Read-Repository "$metadata/Release"
        $signed = Read-Repository "$metadata/InRelease"
        $index = Read-Repository "$metadata/main/binary-amd64/Packages"
        $packages = if ($index.Content -is [byte[]]) {
            [Text.Encoding]::UTF8.GetString($index.Content)
        } else { [string]$index.Content }
        $versionPattern = [regex]::Escape($version)
        $entry = ($packages -split '\r?\n\r?\n') | Where-Object {
            $_ -match '(?m)^Package: syspulse\r?$' -and
            $_ -match "(?m)^Version: $versionPattern\r?$" -and
            $_ -match '(?m)^Architecture: amd64\r?$' -and
            $_ -match "(?m)^SHA256: $sha256\r?$"
        } | Select-Object -First 1
        if ($entry -notmatch '(?m)^Filename: (?<file>\S+\.deb)\r?$') {
            throw 'Packages does not yet index the expected version and SHA-256'
        }
        $remoteFile = $Matches.file -replace '^\./', ''
        $remote = Read-Repository $remoteFile
        $actual = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($remote.Content)).ToLowerInvariant()
        if ($actual -ne $sha256) { throw 'Downloaded package SHA-256 does not match the build' }
        Write-Host "Release HTTP $($release.StatusCode), InRelease HTTP $($signed.StatusCode), Packages HTTP $($index.StatusCode)"
        Write-Host "Indexed and downloaded syspulse $version amd64 from $remoteFile"
        Write-Host "SHA-256 $sha256"
        exit 0
    } catch {
        if ($attempt -eq 11) { throw }
        Start-Sleep -Seconds 5
    }
}
