# 以管理员身份运行：回滚 initrd 到官方版本
$ErrorActionPreference = 'Stop'
$Tools  = 'C:\Program Files\WSL\tools'
$Initrd = Join-Path $Tools 'initrd.img'
$Backup = Join-Path $Tools 'initrd.img.bak'
$Log    = 'C:\src\wsl\research\restore-result.txt'

"START $(Get-Date -Format 'HH:mm:ss')" | Set-Content -Path $Log
try {
    wsl --shutdown
    Start-Sleep -Seconds 2
    if (-not (Test-Path $Backup)) { throw '备份不存在' }
    Copy-Item $Backup $Initrd -Force
    Add-Content $Log 'RESTORED=OK'
    $len = (Get-Item $Initrd).Length
    Add-Content $Log "SIZE=$len"
    Add-Content $Log 'RESULT=PASS'
}
catch {
    Add-Content $Log "ERROR: $_"
    Add-Content $Log 'RESULT=FAIL'
}
