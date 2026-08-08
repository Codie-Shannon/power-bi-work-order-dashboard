param(
    [switch]$SkipGitCleanCheck,
    [switch]$SkipManualReview
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Get-PngInfo {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $Bytes = [System.IO.File]::ReadAllBytes($Path)

    if ($Bytes.Length -lt 24) {
        throw "PNG file is too small: $Path"
    }

    $ExpectedSignature = [byte[]](
        0x89, 0x50, 0x4E, 0x47,
        0x0D, 0x0A, 0x1A, 0x0A
    )

    for ($Index = 0; $Index -lt 8; $Index++) {
        if ($Bytes[$Index] -ne $ExpectedSignature[$Index]) {
            throw "File is not encoded as PNG: $Path"
        }
    }

    $Width = (
        ([int64]$Bytes[16] -shl 24) -bor
        ([int64]$Bytes[17] -shl 16) -bor
        ([int64]$Bytes[18] -shl 8) -bor
        [int64]$Bytes[19]
    )

    $Height = (
        ([int64]$Bytes[20] -shl 24) -bor
        ([int64]$Bytes[21] -shl 16) -bor
        ([int64]$Bytes[22] -shl 8) -bor
        [int64]$Bytes[23]
    )

    return [pscustomobject]@{
        Width = $Width
        Height = $Height
    }
}

function Get-PbixInfo {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "PBIX file was not found: $Path"
    }

    $File = Get-Item -LiteralPath $Path -Force

    # PBIX validity is determined by package signature and ZIP structure, not an arbitrary byte threshold.

    $Bytes = [System.IO.File]::ReadAllBytes($Path)

    if (
        $Bytes.Length -lt 4 -or
        $Bytes[0] -ne 0x50 -or
        $Bytes[1] -ne 0x4B
    ) {
        throw "PBIX file does not have a ZIP package signature: $Path"
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem

    $Archive = $null

    try {
        $Archive = [System.IO.Compression.ZipFile]::OpenRead($Path)

        if ($Archive.Entries.Count -lt 3) {
            throw "PBIX package contains too few entries: $Path"
        }

        $EntryNames = @(
            $Archive.Entries |
            ForEach-Object {
                $_.FullName
            }
        )

        return [pscustomobject]@{
            Length = $File.Length
            EntryCount = $Archive.Entries.Count
            EntryNames = $EntryNames
            Sha256 = (
                Get-FileHash `
                    -LiteralPath $Path `
                    -Algorithm SHA256
            ).Hash
        }
    }
    catch {
        throw "PBIX package could not be opened: $Path`r`n$($_.Exception.Message)"
    }
    finally {
        if ($Archive) {
            $Archive.Dispose()
        }
    }
}

if (
    -not $SkipGitCleanCheck -and
    (Test-Path '.git' -PathType Container) -and
    (git status --porcelain)
) {
    throw 'Working tree must be clean before release verification.'
}

$RequiredFiles = @(
    'README.md'
    'WorkOrderDashboard.pbix'
    'sample_work_orders.csv'
    'dashboard-preview.png'
    'SECURITY.md'
    'RIGHTS_AND_LICENSING.md'
    'CHANGELOG.md'
    'docs/MASTER.md'
    'docs/CURRENT_BUCKET.md'
    'docs/REPRODUCTION.md'
    'docs/MEASURE_CATALOGUE.md'
    'docs/project-state.json'
    'docs/release-notes/v1.0.0.md'
    'docs/screenshot-groups/screenshot-group-01-operational-reporting/README.md'
    'docs/screenshot-groups/screenshot-group-01-operational-reporting/01-dashboard-overview.png'
)

foreach ($RelativePath in $RequiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $Root $RelativePath) -PathType Leaf)) {
        throw "Required file is missing: $RelativePath"
    }
}

$PbixPath = Join-Path $Root 'WorkOrderDashboard.pbix'
$PbixInfo = Get-PbixInfo -Path $PbixPath

$CsvPath = Join-Path $Root 'sample_work_orders.csv'
$Rows = @(Import-Csv -LiteralPath $CsvPath)

if ($Rows.Count -lt 1) {
    throw 'sample_work_orders.csv contains no data rows.'
}

$Headers = @($Rows[0].PSObject.Properties.Name)

if ($Headers.Count -lt 5) {
    throw 'sample_work_orders.csv contains too few columns.'
}

if (($Headers | Sort-Object -Unique).Count -ne $Headers.Count) {
    throw 'sample_work_orders.csv contains duplicate column names.'
}

$PreviewPath = Join-Path $Root 'dashboard-preview.png'
$EvidencePath = Join-Path `
    $Root `
    'docs/screenshot-groups/screenshot-group-01-operational-reporting/01-dashboard-overview.png'

$PreviewInfo = Get-PngInfo -Path $PreviewPath
$EvidenceInfo = Get-PngInfo -Path $EvidencePath

foreach ($ImageInfo in @($PreviewInfo, $EvidenceInfo)) {
    if ($ImageInfo.Width -lt 1000 -or $ImageInfo.Height -lt 500) {
        throw 'Dashboard evidence is smaller than the approved review size.'
    }

    if ($ImageInfo.Width -le $ImageInfo.Height) {
        throw 'Dashboard evidence must be landscape.'
    }
}

$PreviewHash = (Get-FileHash -LiteralPath $PreviewPath -Algorithm SHA256).Hash
$EvidenceHash = (Get-FileHash -LiteralPath $EvidencePath -Algorithm SHA256).Hash

if ($PreviewHash -ne $EvidenceHash) {
    throw 'Formal SG01 evidence does not match dashboard-preview.png.'
}

$ReviewPath = Join-Path `
    $Root `
    'docs/manual-validation/v1.0.0-powerbi-review.json'

if (-not $SkipManualReview) {
    if (-not (Test-Path -LiteralPath $ReviewPath -PathType Leaf)) {
        throw 'Manual Power BI review record is missing.'
    }

    $Review = Get-Content -LiteralPath $ReviewPath -Raw | ConvertFrom-Json

    if ($Review.approved -ne $true) {
        throw 'Manual Power BI review is not approved.'
    }

    if ([string]$Review.pbixSha256 -ne $PbixInfo.Sha256) {
        throw 'Manual review PBIX hash does not match the current report.'
    }

    $CsvHash = (Get-FileHash -LiteralPath $CsvPath -Algorithm SHA256).Hash

    if ([string]$Review.csvSha256 -ne $CsvHash) {
        throw 'Manual review CSV hash does not match the current source data.'
    }

    if ([string]$Review.previewSha256 -ne $PreviewHash) {
        throw 'Manual review preview hash does not match the current screenshot.'
    }
}

$TrackedFiles = @()

if (Test-Path '.git' -PathType Container) {
    $TrackedFiles = @(
        git -c core.quotepath=false ls-files
    )

    $ForbiddenTracked = @(
        '.env'
        'artifacts/'
        '.sg1-backup-'
    )

    foreach ($TrackedFile in $TrackedFiles) {
        $Normalised = $TrackedFile.Replace('\', '/')

        foreach ($Prefix in $ForbiddenTracked) {
            if (
                $Normalised -eq $Prefix -or
                $Normalised.StartsWith($Prefix)
            ) {
                throw "Generated or private path is tracked: $TrackedFile"
            }
        }
    }
}

$TextExtensions = @(
    '.md', '.csv', '.json', '.yml', '.yaml', '.txt', '.gitignore'
)

$TextFiles = @(
    foreach ($TrackedFile in $TrackedFiles) {
        $Normalised = $TrackedFile.Replace('\', '/')

        if ($Normalised -eq 'tools/verify-repository.ps1') {
            continue
        }

        $FullPath = Join-Path $Root $TrackedFile

        if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
            continue
        }

        $Extension = [System.IO.Path]::GetExtension($FullPath).ToLowerInvariant()

        if (
            $Extension -in $TextExtensions -or
            $Normalised -eq '.gitignore'
        ) {
            Get-Item -LiteralPath $FullPath -Force
        }
    }
)

$PathPatterns = @(
    '(?i)[A-Za-z]:[/\\]Users[/\\][^/\\]+[/\\]'
    '(?i)/Users/[^/]+/'
    '(?i)/home/[^/]+/'
)

$SecretPatterns = @(
    '(?i)password\s*[:=]\s*[^\s#]+'
    '(?i)client[_-]?secret\s*[:=]\s*[^\s#]+'
    '(?i)-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----'
)

$Findings = @()

foreach ($Pattern in @($PathPatterns + $SecretPatterns)) {
    $Findings += @(
        $TextFiles |
        Select-String -Pattern $Pattern -ErrorAction SilentlyContinue
    )
}

if ($Findings.Count -gt 0) {
    $Summary = $Findings |
        ForEach-Object {
            "$($_.Path):$($_.LineNumber)"
        }

    throw (
        "Machine-specific paths or secret-shaped values were found:`r`n" +
        ($Summary -join "`r`n")
    )
}

$ReportRoot = Join-Path $Root 'artifacts/validation'
New-Item -ItemType Directory -Force -Path $ReportRoot | Out-Null

$Report = @(
    'Power BI Work Order Dashboard repository verification passed.'
    "PBIX bytes:       $($PbixInfo.Length)"
    "PBIX entries:     $($PbixInfo.EntryCount)"
    "CSV rows:         $($Rows.Count)"
    "CSV columns:      $($Headers.Count)"
    "Screenshot size:  $($EvidenceInfo.Width) x $($EvidenceInfo.Height)"
    "Manual review:    $(-not $SkipManualReview)"
)

[System.IO.File]::WriteAllLines(
    (Join-Path $ReportRoot 'repository-verification.txt'),
    $Report,
    (New-Object System.Text.UTF8Encoding($false))
)

$Report | ForEach-Object { Write-Host $_ }
