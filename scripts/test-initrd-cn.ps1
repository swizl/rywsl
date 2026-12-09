# 需以管理员身份运行：临时替换 WSL initrd 为中文路径版本并验证，结束后自动恢复
$ErrorActionPreference = 'Stop'
$Tools = 'C:\Program Files\WSL\tools'
$Initrd = Join-Path $Tools 'initrd.img'
$Backup = Join-Path $Tools 'initrd.img.bak'
$CnImage = 'C:\src\wsl\research\artifacts\initrd-cn.img'
$Log = 'C:\src\wsl\research\test-cn-result.txt'

function Write-Result($text) { $text | Tee-Object -FilePath $Log -Append }

"=== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ===" | Set-Content -Path $Log
try {
    if (-not (Test-Path $CnImage)) { throw "缺少 $CnImage" }
    if (-not (Test-Path $Backup)) { Copy-Item $Initrd $Backup -Force }
    wsl --shutdown
    Start-Sleep -Seconds 2
    Copy-Item $CnImage $Initrd -Force
    Write-Result 'REPLACED=OK'

    $out = wsl -d AlpineCN -- sh -c "echo INITOK; cat /进程/1/comm; ls /" 2>&1
    Write-Result "ALPINECN:`n$out"

    $out2 = wsl -d Ubuntu-20.04 -u root -- sh -c "echo INITOK; ls /" 2>&1
    Write-Result "UBUNTU:`n$out2"

    $ok = (($out + $out2) -join "`n") -match 'INITOK'
    Write-Result ("RESULT=" + $(if ($ok) { 'PASS' } else { 'FAIL' }))
}
catch {
    Write-Result "ERROR: $_"
    Write-Result 'RESULT=FAIL'
}
finally {
    wsl --shutdown
    Start-Sleep -Seconds 2
    if (Test-Path $Backup) { Copy-Item $Backup $Initrd -Force }
    Write-Result 'RESTORED=OK'
}
Get-Content $Log
