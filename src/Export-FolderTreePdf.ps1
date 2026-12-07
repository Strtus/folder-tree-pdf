[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [string] $Folder,
    [Parameter(Mandatory = $true)] [string] $OutputPdf,
    [ValidateRange(0, [int]::MaxValue)] [int] $Depth = [int]::MaxValue
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Get-Item -LiteralPath $Folder
if ($root -isnot [IO.DirectoryInfo]) { throw 'Folder must be a directory.' }
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPdf)
if ([IO.Path]::GetExtension($destination) -ne '.pdf') { throw 'OutputPdf must end in .pdf.' }
if (Test-Path -LiteralPath $destination) { throw "Output already exists: $destination" }
if (-not (Test-Path -LiteralPath ([IO.Path]::GetDirectoryName($destination)) -PathType Container)) {
    throw "The output directory does not exist: $destination"
}

$branch = ([string][char]0x251C) + ([string][char]0x2500) * 2 + ' '
$lastBranch = ([string][char]0x2514) + ([string][char]0x2500) * 2 + ' '
$branchIndent = ([string][char]0x2502) + '   '
$noteFileName = '.folder-note.txt'
# Offline, RecallOnOpen, and RecallOnDataAccess. Older .NET versions lack the recall flags.
$unavailableNoteAttributes = 0x441000 -bor [int][IO.FileAttributes]::ReparsePoint
$entries = [Collections.Generic.List[object]]::new()

function Get-LocalNoteFile([IO.DirectoryInfo] $Directory, [string] $Name) {
    $file = Get-Item -LiteralPath (Join-Path $Directory.FullName $Name) -Force -ErrorAction SilentlyContinue
    if ($file -is [IO.FileInfo] -and -not ([int]$file.Attributes -band $unavailableNoteAttributes)) {
        $file
    }
}

function Get-FolderNote([IO.DirectoryInfo] $Directory) {
    if ([int]$Directory.Attributes -band $unavailableNoteAttributes) { return }

    $file = Get-LocalNoteFile $Directory $noteFileName
    if ($file) {
        try {
            $reader = [IO.StreamReader]::new($file.FullName, [Text.Encoding]::UTF8)
            try { $note = $reader.ReadLine() } finally { $reader.Dispose() }
            if (-not [string]::IsNullOrWhiteSpace($note)) { return '  # ' + $note.Trim() }
        } catch [IO.IOException], [UnauthorizedAccessException] {
            # A missing or unreadable note should not stop the export.
        }
    }

    $ini = Get-LocalNoteFile $Directory 'desktop.ini'
    if ($ini) {
        try {
            $inShellClassInfo = $false
            foreach ($line in [IO.File]::ReadLines($ini.FullName, [Text.Encoding]::Default)) {
                if ($line -match '^\s*\[([^\]]+)\]') {
                    $inShellClassInfo = $Matches[1] -eq '.ShellClassInfo'
                } elseif ($inShellClassInfo -and $line -match '^\s*InfoTip\s*=\s*(.+)$') {
                    $tip = $Matches[1].Trim()
                    if ($tip -and -not $tip.StartsWith('@')) { return '  # ' + $tip }
                }
            }
        } catch [IO.IOException], [UnauthorizedAccessException] {
            # Explorer settings are optional.
        }
    }
}

$entries.Add(@{ Prefix = ''; Continuation = ''; Label = $root.FullName.TrimEnd('\') + '\' + (Get-FolderNote $root) })

function Add-TreeLines([IO.DirectoryInfo] $Directory, [string] $Indent, [int] $LevelsLeft) {
    if ($LevelsLeft -eq 0) { return }
    $children = @(Get-ChildItem -LiteralPath $Directory.FullName |
        Where-Object { $_.PSIsContainer -or $_.Name -ne $noteFileName } |
        Sort-Object -Property @{Expression = 'PSIsContainer'; Descending = $true}, 'Name')
    for ($index = 0; $index -lt $children.Count; $index++) {
        $child = $children[$index]
        $isLast = $index -eq $children.Count - 1
        $connector = if ($isLast) { $lastBranch } else { $branch }
        $suffix = if ($child.PSIsContainer) { '/' + (Get-FolderNote $child) } else { '' }
        $continuation = $Indent + $(if ($isLast) { '    ' } else { $branchIndent })
        $entries.Add(@{ Prefix = $Indent + $connector; Continuation = $continuation; Label = $child.Name + $suffix })
        if ($child.PSIsContainer -and -not ($child.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Add-TreeLines $child $continuation ($LevelsLeft - 1)
        }
    }
}

Add-TreeLines $root '' $Depth

$document = [Drawing.Printing.PrintDocument]::new()
$font = [Drawing.Font]::new('Consolas', 9.5)
$format = [Drawing.StringFormat]::GenericTypographic
$format.FormatFlags = [Drawing.StringFormatFlags]::MeasureTrailingSpaces -bor [Drawing.StringFormatFlags]::NoWrap
$state = @{ NextLine = 0 }

function Split-PrintEntry($Entry, [Drawing.Graphics] $Graphics, [single] $Width) {
    $prefix = $Entry.Prefix
    $rest = $Entry.Label
    $unbounded = [Drawing.SizeF]::new(32767, 32767)
    while ($rest.Length -gt 0) {
        if ($Graphics.MeasureString($prefix + $rest, $font, $unbounded, $format).Width -le $Width) {
            $prefix + $rest
            return
        }

        $points = [Globalization.StringInfo]::ParseCombiningCharacters($rest)
        $end = 0
        foreach ($boundary in @($points | Select-Object -Skip 1) + $rest.Length) {
            if ($Graphics.MeasureString($prefix + $rest.Substring(0, $boundary), $font, $unbounded, $format).Width -gt $Width) {
                break
            }
            $end = $boundary
        }
        if ($end -eq 0) { throw 'This tree is too deeply indented to fit. Try a smaller Depth.' }
        $prefix + $rest.Substring(0, $end)
        $rest = $rest.Substring($end)
        $prefix = $Entry.Continuation
    }
}

$printPage = [Drawing.Printing.PrintPageEventHandler] {
    param($sender, $page)

    $box = $page.MarginBounds
    $graphics = $page.Graphics
    $graphics.TranslateTransform(-$page.PageSettings.HardMarginX, -$page.PageSettings.HardMarginY)
    $lineHeight = [single]($font.SizeInPoints / 72 * 100 * 1.10)
    $y = [single]$box.Top

    while ($state.NextLine -lt $entries.Count) {
        $rows = @(Split-PrintEntry $entries[$state.NextLine] $graphics $box.Width)
        if ($y + $rows.Count * $lineHeight -gt $box.Bottom) {
            if ($y -eq $box.Top) { throw 'A tree line is too long to fit on a page.' }
            $page.HasMorePages = $true
            return
        }
        foreach ($row in $rows) {
            $origin = [Drawing.PointF]::new($box.Left, $y)
            $graphics.DrawString($row, $font, [Drawing.Brushes]::Black, $origin, $format)
            $y += $lineHeight
        }
        $state.NextLine++
    }

    $page.HasMorePages = $false
}

try {
    $document.PrinterSettings.PrinterName = 'Microsoft Print to PDF'
    if (-not $document.PrinterSettings.IsValid) { throw 'Microsoft Print to PDF is unavailable.' }
    $document.PrinterSettings.PrintToFile = $true
    $document.PrinterSettings.PrintFileName = $destination
    $document.DocumentName = [IO.Path]::GetFileNameWithoutExtension($destination)
    $document.PrintController = [Drawing.Printing.StandardPrintController]::new()
    $document.DefaultPageSettings.Margins = [Drawing.Printing.Margins]::new(45, 45, 45, 45)
    $a4 = $document.PrinterSettings.PaperSizes | Where-Object Kind -eq A4 | Select-Object -First 1
    if ($a4) { $document.DefaultPageSettings.PaperSize = $a4 }
    $document.add_PrintPage($printPage)
    $document.Print()
} finally {
    $document.remove_PrintPage($printPage)
    $format.Dispose()
    $font.Dispose()
    $document.Dispose()
}

$timeout = (Get-Date).AddSeconds(20)
do {
    if (Test-Path -LiteralPath $destination -PathType Leaf) {
        try {
            $pdf = [IO.File]::Open($destination, 'Open', 'Read', 'ReadWrite')
            try {
                $tail = [byte[]]::new([Math]::Min($pdf.Length, 512))
                $pdf.Position = $pdf.Length - $tail.Length
                $read = $pdf.Read($tail, 0, $tail.Length)
                if ([Text.Encoding]::ASCII.GetString($tail, 0, $read).Contains('%%EOF')) {
                    Write-Output $destination
                    return
                }
            } finally {
                $pdf.Dispose()
            }
        } catch [IO.IOException] {
            # The print spooler may still have the destination open.
        }
    }
    Start-Sleep -Milliseconds 100
} while ((Get-Date) -lt $timeout)
throw "No completed PDF was found at $destination."
