# 以管理员身份运行：把 initrd 替换为中文路径版本并实测；失败自动回滚
$ErrorActionPreference = 'Stop'
$Tools  = 'C:\Program Files\WSL\tools'
$Initrd = Join-Path $Tools 'initrd.img'
$Backup = Join-Path $Tools 'initrd.img.bak'
$Cn     = 'C:\src\wsl\research\artifacts\initrd-cn.img'
$Log    = 'C:\src\wsl\research\replace-result.txt'

"START $(Get-Date -Format 'HH:mm:ss')" | Set-Content -Path $Log
$ok = $false
try {
    if (-not (Test-Path $Cn)) { throw "缺少 $Cn" }
    if (-not (Test-Path $Backup)) { Copy-Item $Initrd $Backup -Force }
    Add-Content $Log 'BACKUP=OK'

    wsl --shutdown
    Start-Sleep -Seconds 3
    Copy-Item $Cn $Initrd -Force
    Add-Content $Log 'REPLACED=OK'

    $out = (wsl -d AlpineCN -- sh -c "echo INITOK; cat /proc/1/comm; ls /" 2>&1) | Out-String
    Add-Content $Log "--- AlpineCN ---`n$out"

    $mnt = (wsl -d AlpineCN -- sh -c "grep -E ' /(进程|设备|系统|运行) ' /proc/mounts" 2>&1) | Out-String
    Add-Content $Log "--- mounts ---`n$mnt"

    if ($out -match 'INITOK') { $ok = $true }
}
catch {
    Add-Content $Log "ERROR: $_"
}
finally {
    if ($ok) {
        Add-Content $Log 'RESULT=PASS'
    }
    else {
        wsl --shutdown
        Start-Sleep -Seconds 3
        if (Test-Path $Backup) { Copy-Item $Backup $Initrd -Force }
        Add-Content $Log 'ROLLED_BACK=OK'
        Add-Content $Log 'RESULT=FAIL'
    }
}
