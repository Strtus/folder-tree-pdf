#requires -Version 5.1

$ErrorActionPreference = 'Stop'
$installRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'FolderTreePdf'
$registryParent = 'Software\Classes\Directory\shell'
$registryName = 'FolderTreePdf.Export'
$parent = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($registryParent, $true)
if ($parent) {
    try {
        $menu = $parent.OpenSubKey($registryName)
        if ($menu) {
            try {
                if ($menu.GetValue('MUIVerb') -ne '导出文件树为 PDF') {
                    throw 'The context-menu key does not match FolderTreePdf.'
                }
            } finally { $menu.Dispose() }
            $parent.DeleteSubKeyTree($registryName, $false)
        }
    } finally { $parent.Dispose() }
}

if ([IO.Directory]::Exists($installRoot)) {
    foreach ($name in @('Export-FolderTreePdf.ps1', 'RunMenu.ps1', 'Launch.vbs')) {
        [IO.File]::Delete((Join-Path $installRoot $name))
    }
    if ([IO.Directory]::GetFileSystemEntries($installRoot).Count -eq 0) {
        [IO.Directory]::Delete($installRoot)
    }
}

if (-not ('FolderTreePdf.ShellChange' -as [type])) {
    Add-Type -Namespace FolderTreePdf -Name ShellChange -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(uint eventId, uint flags, System.IntPtr item1, System.IntPtr item2);
'@
}
[FolderTreePdf.ShellChange]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
Write-Output 'FolderTreePdf uninstalled for the current user.'
