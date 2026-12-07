#requires -Version 5.1

$ErrorActionPreference = 'Stop'
$installRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'FolderTreePdf'
$registryPath = 'Software\Classes\Directory\shell\FolderTreePdf.Export'
$menuName = '导出文件树为 PDF'
$wscript = Join-Path ([Environment]::SystemDirectory) 'wscript.exe'
$launcher = Join-Path $installRoot 'Launch.vbs'
$modes = @(
    @{ Key = '01.Depth1'; Label = '展开一层'; Argument = '1' }
    @{ Key = '02.Depth2'; Label = '展开两层'; Argument = '2' }
    @{ Key = '03.All'; Label = '展开全部'; Argument = 'all' }
)
$source = Join-Path $PSScriptRoot 'src'
$files = @('Export-FolderTreePdf.ps1', 'RunMenu.ps1', 'Launch.vbs')
foreach ($name in $files) {
    if (-not [IO.File]::Exists((Join-Path $source $name))) {
        throw "Missing source file: src\$name"
    }
}

$existing = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($registryPath)
if ($existing) {
    try {
        if ($existing.GetValue('MUIVerb') -ne $menuName) {
            throw 'The FolderTreePdf context-menu key is already used by another entry.'
        }
        $legacy = $existing.OpenSubKey('command')
        if ($legacy) {
            try {
                $legacyCommand = '"{0}" //nologo "{1}" "%1"' -f $wscript, $launcher
                if ($legacy.SubKeyCount -gt 0 -or $legacy.GetValue('') -ne $legacyCommand) {
                    throw 'The existing context-menu command does not match the FolderTreePdf launcher.'
                }
            } finally { $legacy.Dispose() }
        }
    } finally { $existing.Dispose() }
}

[IO.Directory]::CreateDirectory($installRoot) | Out-Null
foreach ($name in $files) {
    $destination = Join-Path $installRoot $name
    $temporary = Join-Path $installRoot ('.install-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::Copy((Join-Path $source $name), $temporary)
        if ([IO.File]::Exists($destination)) {
            [IO.File]::Replace($temporary, $destination, [NullString]::Value)
        } else {
            [IO.File]::Move($temporary, $destination)
        }
    } finally { [IO.File]::Delete($temporary) }
}

$menu = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($registryPath)
try {
    foreach ($mode in $modes) {
        $item = $menu.CreateSubKey('shell\' + $mode.Key)
        try {
            $item.SetValue('MUIVerb', $mode.Label)
            $item.SetValue('MultiSelectModel', 'Single')
            $command = $item.CreateSubKey('command')
            try {
                $command.SetValue('', ('"{0}" //nologo "{1}" {2} "%1"' -f $wscript, $launcher, $mode.Argument))
            } finally { $command.Dispose() }
        } finally { $item.Dispose() }
    }
    $menu.SetValue('', '')
    $menu.SetValue('MUIVerb', $menuName)
    $menu.SetValue('MultiSelectModel', 'Single')
    $menu.SetValue('SubCommands', '')
    $menu.DeleteSubKey('command', $false)
} finally { $menu.Dispose() }

if (-not ('FolderTreePdf.ShellChange' -as [type])) {
    Add-Type -Namespace FolderTreePdf -Name ShellChange -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(uint eventId, uint flags, System.IntPtr item1, System.IntPtr item2);
'@
}
[FolderTreePdf.ShellChange]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
Write-Output 'FolderTreePdf installed for the current user.'
