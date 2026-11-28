$ErrorActionPreference = 'Stop'
$workspace = Split-Path $PSScriptRoot
$base = 'http://127.0.0.1:8081/service/rest/v1'
$adminFile = Join-Path $workspace 'private/admin-password.txt'
$newAdmin = !(Test-Path $adminFile)
if ($newAdmin) {
    $adminPassword = (docker exec practice5-nexus cat /nexus-data/admin.password).Trim()
    if ($LASTEXITCODE) { throw 'Cannot read initial Nexus admin password' }
} else {
    $adminPassword = Get-Content -Raw -LiteralPath $adminFile
}

function Set-AdminAuth([string]$Password) {
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("admin:${Password}"))
    $script:headers = @{Authorization = "Basic $encoded"}
}

function Invoke-Nexus([string]$Method, [string]$Path, $Payload) {
    $params = @{Method=$Method; Uri="$base/$Path"; Headers=$headers; TimeoutSec=30; ContentType='application/json'}
    if ($null -ne $Payload) { $params.Body = ConvertTo-Json -Depth 8 -InputObject $Payload -Compress }
    try {
        Invoke-RestMethod @params
    } catch {
        throw "Nexus API $Method $Path failed with HTTP $([int]$_.Exception.Response.StatusCode)"
    }
}

Set-AdminAuth $adminPassword
if ($newAdmin) {
    $password = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(24)).ToLowerInvariant()
    Invoke-WebRequest "$base/security/users/admin/change-password" -Method Put -ContentType text/plain `
        -UseBasicParsing -TimeoutSec 30 -Headers $headers -Body $password | Out-Null
    Set-Content -LiteralPath $adminFile -Value $password -NoNewline
    Set-AdminAuth $password
}
$anonymous = Invoke-Nexus Get 'security/anonymous'
if ($anonymous.enabled) {
    $anonymous.enabled = $false
    Invoke-Nexus Put 'security/anonymous' $anonymous | Out-Null
}
$repos = Invoke-Nexus Get repositories
if (!($repos | Where-Object name -EQ syspulse)) {
    $repo = @{
        name = 'syspulse'
        online = $true
        storage = @{blobStoreName='default'; strictContentTypeValidation=$true; writePolicy='ALLOW'}
        apt = @{distribution='stable'}
        aptSigning = @{
            keypair = Get-Content -Raw -LiteralPath (Join-Path $workspace 'private/syspulse-signing.asc')
            passphrase = Get-Content -Raw -LiteralPath (Join-Path $workspace 'private/signing-passphrase.txt')
        }
    }
    Invoke-Nexus Post 'repositories/apt/hosted' $repo | Out-Null
}
$roleId = 'practice5-syspulse-deploy'
$role = @{
    id = $roleId
    name = 'SysPulse APT publisher'
    description = 'Read and deploy only to the syspulse APT repository'
    privileges = @('nx-repository-view-apt-syspulse-browse', 'nx-repository-view-apt-syspulse-read',
        'nx-repository-view-apt-syspulse-add', 'nx-repository-view-apt-syspulse-edit')
    roles = @()
}
if (!(Invoke-Nexus Get 'security/roles' | Where-Object id -EQ $roleId)) {
    Invoke-Nexus Post 'security/roles' $role | Out-Null
}
if (!(Invoke-Nexus Get 'security/users?userId=deployer' | Where-Object userId -EQ deployer)) {
    Invoke-Nexus Post 'security/users' @{
        userId='deployer'; firstName='SysPulse'; lastName='Publisher'; emailAddress='practice5@example.invalid'
        password=Get-Content -Raw -LiteralPath (Join-Path $workspace 'private/deployer-password.txt')
        status='active'; roles=@($roleId)
    } | Out-Null
}
$config = Invoke-Nexus Get 'repositories/apt/hosted/syspulse'
if ($config.apt.distribution -ne 'stable' -or $config.storage.writePolicy -ne 'ALLOW') {
    throw 'Unexpected APT distribution or write policy'
}
[pscustomobject]@{
    Repository=$config.name; Format=$config.format; Type=$config.type; Online=$config.online
    Distribution=$config.apt.distribution; WritePolicy=$config.storage.writePolicy
    BlobStore=$config.storage.blobStoreName; PublisherRole=$roleId; Privileges=$role.privileges -join ', '
} | Format-List
