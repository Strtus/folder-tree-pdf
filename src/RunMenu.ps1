$ErrorActionPreference = 'Stop'
$stagingPdf = $null

try {
    $mode = $env:FolderTreePdf_DepthMode
    if ([string]::IsNullOrEmpty($mode)) { $mode = 'legacy' }
    $selection = switch ($mode) {
        '1' { @{ Depth = 1; Suffix = '-一层' } }
        '2' { @{ Depth = 2; Suffix = '-两层' } }
        'all' { @{ Depth = [int]::MaxValue; Suffix = '-全部' } }
        'legacy' { @{ Depth = 4; Suffix = '' } }
        default { throw '无法识别所选的导出层级。' }
    }

    $folder = Get-Item -LiteralPath $env:FolderTreePdf_SelectedFolder
    if ($folder -isnot [IO.DirectoryInfo] -or $null -eq $folder.Parent) {
        throw '请选择一个普通文件夹。'
    }

    $outputDirectory = $folder.Parent.FullName
    $stagingPdf = Join-Path $outputDirectory ('.FolderTreePdf-' + [Guid]::NewGuid().ToString('N') + '.pdf')
    $exporter = Join-Path $PSScriptRoot 'Export-FolderTreePdf.ps1'
    & $exporter -Folder $folder.FullName -OutputPdf $stagingPdf -Depth $selection.Depth | Out-Null

    $baseName = $folder.Name + '-文件树' + $selection.Suffix
    $version = 1
    while ($true) {
        $suffix = if ($version -eq 1) { '' } else { " ($version)" }
        $destination = Join-Path $outputDirectory ($baseName + $suffix + '.pdf')
        try {
            [IO.File]::Move($stagingPdf, $destination)
            break
        } catch [IO.IOException] {
            if (-not (Test-Path -LiteralPath $destination)) { throw }
            $version++
        }
    }
} catch {
    $popup = New-Object -ComObject WScript.Shell
    $message = "PDF 导出失败。" + [Environment]::NewLine + $_.Exception.Message
    $popup.Popup($message, 12, '导出文件树为 PDF', 48) | Out-Null
} finally {
    if ($stagingPdf -and (Test-Path -LiteralPath $stagingPdf -PathType Leaf)) {
        Remove-Item -LiteralPath $stagingPdf -Force -ErrorAction SilentlyContinue
    }
}