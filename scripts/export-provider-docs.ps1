param(
    [string[]]$Providers = @('cloudflare', 'azurerm', 'azuread'),
    [string]$Ref = 'main',
    [string]$Output = 'docs/providers',
    [string]$ModuleOutput = 'docs/modules',
    [switch]$ModuleOnly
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

$moduleCatalog = @{
    'avm-res-network-virtualnetwork' = @{ Source = 'Azure/avm-res-network-virtualnetwork/azurerm'; Repo = 'Azure/terraform-azurerm-avm-res-network-virtualnetwork'; Version = '0.23.0' }
    'avm-res-compute-virtualmachine' = @{ Source = 'Azure/avm-res-compute-virtualmachine/azurerm'; Repo = 'Azure/terraform-azurerm-avm-res-compute-virtualmachine'; Version = '0.22.1' }
}

function Export-ModuleDocs {
    param([string]$Name, [hashtable]$Module, [string]$DestinationRoot, [System.Net.Http.HttpClient]$HttpClient, $ResolvedModules)

    $resolved = $ResolvedModules | Where-Object { $_.Source -eq "registry.terraform.io/$($Module.Source)" -and $_.Version } | Select-Object -First 1
    $version = if ($resolved) { [string]$resolved.Version } else { [string]$Module.Version }
    $tag = "v$version"
    $url = "https://codeload.github.com/$($Module.Repo)/zip/refs/tags/$tag"
    Write-Host "Downloading module $($Module.Repo) ($tag)..."
    try { $bytes = $HttpClient.GetByteArrayAsync($url).GetAwaiter().GetResult() }
    catch {
        $tag = $version
        $url = "https://codeload.github.com/$($Module.Repo)/zip/refs/tags/$tag"
        $bytes = $HttpClient.GetByteArrayAsync($url).GetAwaiter().GetResult()
    }

    $memory = [System.IO.MemoryStream]::new([byte[]]$bytes)
    try { $archive = [System.IO.Compression.ZipArchive]::new($memory, [System.IO.Compression.ZipArchiveMode]::Read, $false) }
    catch { $memory.Dispose(); throw "Could not open module archive for $Name at tag '$tag': $_" }
    try {
        $prefix = ($archive.Entries | Select-Object -First 1).FullName.Split('/')[0] + '/'
        $destination = Join-Path $DestinationRoot $Name
        $copied = [System.Collections.Generic.List[string]]::new()
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName.EndsWith('/') -or -not $entry.FullName.StartsWith($prefix, [StringComparison]::Ordinal)) { continue }
            $relative = $entry.FullName.Substring($prefix.Length)
            if (-not $relative) { continue }
            $extension = [System.IO.Path]::GetExtension($relative).ToLowerInvariant()
            $isRootDoc = $relative -match '^(README\.md|variables\.tf|outputs\.tf)$'
            $isDoc = $relative -match '^docs/' -and $extension -in @('.md', '.tf')
            $isExample = $relative -match '^examples/' -and $extension -in @('.md', '.tf', '.tfvars', '.json', '.yaml', '.yml', '.tftpl', '.txt', '.csv')
            if (-not ($isRootDoc -or $isDoc -or $isExample)) { continue }
            $target = [System.IO.Path]::GetFullPath((Join-Path $destination ($relative -replace '/', [System.IO.Path]::DirectorySeparatorChar)))
            if (-not $target.StartsWith($destination + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe archive path: $relative" }
            New-Item -ItemType Directory -Force -Path ([System.IO.Path]::GetDirectoryName($target)) | Out-Null
            $input = $entry.Open()
            try {
                $output = [System.IO.File]::Create($target)
                try { $input.CopyTo($output) } finally { $output.Dispose() }
            } finally { $input.Dispose() }
            $copied.Add($relative)
        }
        if (-not $copied.Count) { throw "No module README, parameter, documentation, or example files found for $Name at tag '$tag'." }

        $examplesRoot = Join-Path $destination 'examples'
        $exampleGroups = @()
        if (Test-Path -LiteralPath $examplesRoot) {
            $exampleFiles = @(Get-ChildItem -LiteralPath $examplesRoot -Recurse -File | Where-Object { $_.Name -ne '_index.md' })
            $exampleGroups = @($exampleFiles | ForEach-Object {
                $rel = $_.FullName.Substring($examplesRoot.Length).TrimStart('\', '/').Replace('\', '/')
                $parts = $rel -split '[\\/]'
                if ($parts.Count -gt 1) { $parts[0] } else { '(root-level support files; not a standalone scenario)' }
            } | Sort-Object -Unique)
            $lines = [System.Collections.Generic.List[string]]::new()
            $lines.Add("# $Name examples")
            $lines.Add('')
            $lines.Add('Each top-level folder is a separate use-case example. Read and adapt one example at a time; do not combine configurations across folders without checking their assumptions. Original folder names and paths distinguish the examples. The root-level support-files group is not a standalone scenario.')
            $lines.Add('')
            foreach ($group in $exampleGroups) {
                $lines.Add("## $group")
                $lines.Add('')
                $groupFiles = @($exampleFiles | Where-Object {
                    $rel = $_.FullName.Substring($examplesRoot.Length).TrimStart('\', '/').Replace('\', '/')
                    if ($group -eq '(root-level support files; not a standalone scenario)') { $rel -notmatch '/' } else { $rel.StartsWith("$group/", [StringComparison]::Ordinal) }
                })
                $readme = $groupFiles | Where-Object { $_.Name -match '^README\.md$' } | Select-Object -First 1
                if ($readme) {
                    $heading = Get-Content -LiteralPath $readme.FullName | Where-Object { $_ -match '^#\s+' } | Select-Object -First 1
                    if ($heading) { $lines.Add(($heading -replace '^#\s+', '')); $lines.Add('') }
                }
                foreach ($file in $groupFiles) {
                    $rel = $file.FullName.Substring($destination.Length).TrimStart('\', '/').Replace('\', '/')
                    $lines.Add("- ``$rel``")
                }
                $lines.Add('')
            }
            [System.IO.File]::WriteAllLines((Join-Path $examplesRoot '_index.md'), $lines, [System.Text.UTF8Encoding]::new($false))
        }

        $readmePath = Join-Path $destination 'README.md'
        if (Test-Path -LiteralPath $readmePath) {
            $banner = "<!-- Source: https://github.com/$($Module.Repo)/tree/$tag | Registry: https://registry.terraform.io/modules/$($Module.Source)/$version -->`r`n"
            $readme = [System.IO.File]::ReadAllText($readmePath)
            [System.IO.File]::WriteAllText($readmePath, $banner + $readme, [System.Text.UTF8Encoding]::new($false))
        }
        $scenarioCount = @($exampleGroups | Where-Object { $_ -ne '(root-level support files; not a standalone scenario)' }).Count
        return @{
            source = $Module.Source
            repository = $Module.Repo
            version = $version
            ref = $tag
            files = $copied.Count
            example_sets = $exampleGroups
            example_count = $scenarioCount
        }
    } finally { $archive.Dispose(); $memory.Dispose() }
}

$outputRoot = [System.IO.Path]::GetFullPath($Output)
New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null
$summary = [ordered]@{ generated_at = [DateTime]::UtcNow.ToString('o'); providers = [ordered]@{} }
$client = [System.Net.Http.HttpClient]::new()
$client.DefaultRequestHeaders.UserAgent.ParseAdd('terraform-provider-doc-exporter')
try {
    if (-not $ModuleOnly) { foreach ($name in $Providers) {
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
    } }
    if (-not $ModuleOnly) {
        $index = Join-Path $outputRoot '_index.json'
        $summary | ConvertTo-Json -Depth 8 | Set-Content -Encoding utf8 $index
        Write-Host "Wrote provider pages under $outputRoot"
    }

    $moduleOutputRoot = [System.IO.Path]::GetFullPath($ModuleOutput)
    New-Item -ItemType Directory -Force -Path $moduleOutputRoot | Out-Null
    $moduleSummary = [ordered]@{ generated_at = [DateTime]::UtcNow.ToString('o'); modules = [ordered]@{} }
    $resolvedModules = @()
    $resolvedModulesFile = Join-Path (Get-Location) '.terraform/modules/modules.json'
    if (Test-Path -LiteralPath $resolvedModulesFile) {
        $resolvedModules = (Get-Content -LiteralPath $resolvedModulesFile -Raw | ConvertFrom-Json).Modules
    }
    foreach ($name in $moduleCatalog.Keys) {
        $moduleSummary.modules[$name] = Export-ModuleDocs -Name $name -Module $moduleCatalog[$name] -DestinationRoot $moduleOutputRoot -HttpClient $client -ResolvedModules $resolvedModules
        Write-Host ("{0}: {1} files, {2} use-case examples" -f $name, $moduleSummary.modules[$name].files, $moduleSummary.modules[$name].example_count)
    }
    $moduleIndex = Join-Path $moduleOutputRoot '_index.json'
    $moduleSummary | ConvertTo-Json -Depth 8 | Set-Content -Encoding utf8 $moduleIndex
    Write-Host "Wrote module references under $moduleOutputRoot"
} finally { $client.Dispose() }


