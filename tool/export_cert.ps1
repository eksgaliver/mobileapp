# Exports the public signing certificate from the configured upload keystore.
# The store password is read from android/key.properties at runtime and never printed.
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$propsPath = Join-Path $root 'android\key.properties'

$props = @{}
foreach ($line in Get-Content $propsPath) {
    $trimmed = $line.Trim()
    if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
    $index = $trimmed.IndexOf('=')
    if ($index -lt 1) { continue }
    $props[$trimmed.Substring(0, $index).Trim()] = $trimmed.Substring($index + 1).Trim()
}

$keystore = Join-Path $root 'android\keystore\stars-upload.jks'
$alias = $props['keyAlias']
$target = Join-Path $root 'upload_certificate.pem'

if (-not (Test-Path $keystore)) { throw "Keystore not found: $keystore" }

$env:STARS_KS_PASS = $props['storePassword']
try {
    & keytool -export -rfc -keystore $keystore -alias $alias -storepass:env STARS_KS_PASS -file $target
    if ($LASTEXITCODE -ne 0) { throw "keytool exited with $LASTEXITCODE" }
}
finally {
    Remove-Item Env:\STARS_KS_PASS -ErrorAction SilentlyContinue
}

Get-Item $target | Select-Object FullName, Length | Format-List