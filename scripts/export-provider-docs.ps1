param(
    [string[]]$Providers = @('cloudflare', 'azurerm', 'azuread'),
    [string]$Ref = 'main',
    [string]$Output = 'docs/providers'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Net.Http

$catalog = @{
    cloudflare = @{ Repo = 'cloudflare/terraform-provider-cloudflare'; Docs = @{ resources = 'docs/resources'; 'data-sources' = 'docs/data-sources' } }
    azurerm = @{ Repo = 'hashicorp/terraform-provider-azurerm'; Docs = @{ resources = 'website/docs/r'; 'data-sources' = 'website/docs/d' } }
    azuread = @{ Repo = 'hashicorp/terraform-provider-azuread'; Docs = @{ resources = 'docs/resources'; 'data-sources' = 'docs/data-sources' } }
}

$outputRoot = [System.IO.Path]::GetFullPath($Output)
New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null
$summary = [ordered]@{ generated_at = [DateTime]::UtcNow.ToString('o'); providers = [ordered]@{} }
$client = [System.Net.Http.HttpClient]::new()
$client.DefaultRequestHeaders.UserAgent.ParseAdd('terraform-provider-doc-exporter')
try {
    foreach ($name in $Providers) {
        if (-not $catalog.ContainsKey($name)) { throw "Unknown provider '$name'. Choose cloudflare, azurerm, or azuread." }
        $provider = $catalog[$name]
        $url = "https://codeload.github.com/$($provider.Repo)/zip/refs/heads/$Ref"
        Write-Host "Downloading $($provider.Repo) ($Ref)..."
        $bytes = $client.GetByteArrayAsync($url).GetAwaiter().GetResult()
        $memory = [System.IO.MemoryStream]::new([byte[]]$bytes)
        try { $archive = [System.IO.Compression.ZipArchive]::new($memory, [System.IO.Compression.ZipArchiveMode]::Read, $false) }
        catch { $memory.Dispose(); throw "Could not open source archive for $name at ref '$Ref': $_" }
        try {
            $prefix = ($archive.Entries | Select-Object -First 1).FullName.Split('/')[0] + '/'
            $counts = [ordered]@{}
            foreach ($kind in $provider.Docs.Keys) {
                $sourcePrefix = $prefix + $provider.Docs[$kind].Trim('/') + '/'
                $count = 0
                foreach ($entry in $archive.Entries) {
                    if (-not $entry.FullName.StartsWith($sourcePrefix, [StringComparison]::Ordinal)) { continue }
                    $relative = $entry.FullName.Substring($sourcePrefix.Length)
                    if (-not $relative -or $relative.EndsWith('/')) { continue }
                    $extension = [System.IO.Path]::GetExtension($relative).ToLowerInvariant()
                    if ($extension -notin @('.md', '.markdown')) { continue }
                    $relative = $relative -replace '\.markdown$', '.md'
                    $destination = [System.IO.Path]::GetFullPath((Join-Path (Join-Path (Join-Path $outputRoot $name) $kind) ($relative -replace '/', [System.IO.Path]::DirectorySeparatorChar)))
                    if (-not $destination.StartsWith((Join-Path (Join-Path $outputRoot $name) $kind) + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe archive path: $relative" }
                    New-Item -ItemType Directory -Force -Path ([System.IO.Path]::GetDirectoryName($destination)) | Out-Null
                    $inputStream = $entry.Open()
                    try {
                        $outputStream = [System.IO.File]::Create($destination)
                        try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
                    } finally { $inputStream.Dispose() }
                    $count++
                }
                $counts[$kind] = $count
            }
            $total = ($counts.Values | Measure-Object -Sum).Sum
            if (-not $total) { throw "No Markdown pages found for $name; check repository layout or ref '$Ref'." }
            $summary.providers[$name] = @{ repository = $provider.Repo; ref = $Ref; counts = $counts; total = $total }
            Write-Host ("{0}: {1} resources, {2} data sources" -f $name, $counts.resources, $counts['data-sources'])
        } finally { $archive.Dispose(); $memory.Dispose() }
    }
    $index = Join-Path $outputRoot '_index.json'
    $summary | ConvertTo-Json -Depth 8 | Set-Content -Encoding utf8 $index
    Write-Host "Wrote provider pages under $outputRoot"
} finally { $client.Dispose() }


