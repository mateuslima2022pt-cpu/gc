$ErrorActionPreference = 'Continue'
Write-Host 'GLOBAL CHASE - DIAGNOSTICO SOMENTE LEITURA'
foreach ($domain in @('gblprivategames.com','www.gblprivategames.com')) {
  foreach ($kind in @('A','AAAA')) {
    try {
      $records = Resolve-DnsName $domain -Type $kind -DnsOnly -ErrorAction Stop
      Write-Host ($domain + ' ' + $kind + ': ' + (($records | Where-Object IPAddress | Select-Object -ExpandProperty IPAddress) -join ', '))
    } catch { Write-Host ($domain + ' ' + $kind + ': ausente') }
  }
}
foreach ($port in @(80,443,8088)) {
  $listeners = @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)
  if (!$listeners.Count) { Write-Host ('Porta ' + $port + ': livre') }
  foreach ($listener in $listeners) {
    $process = Get-Process -Id $listener.OwningProcess -ErrorAction SilentlyContinue
    Write-Host ('Porta ' + $port + ': ' + $listener.LocalAddress + ' / ' + $process.ProcessName)
  }
}
foreach ($path in @('C:\GlobalChasePainel-v0.2.0\GlobalChase','C:\ProgramData\GlobalChasePanel\config.private.json','C:\GrandChaseS2\02_Codigo_Servidor')) {
  Write-Host ('Existe: ' + $path + ' = ' + (Test-Path -LiteralPath $path))
}
foreach ($proc in @(Get-Process php,php-cgi -ErrorAction SilentlyContinue)) {
  Write-Host ('PHP: ' + $proc.Path)
}
foreach ($taskName in @('GlobalChase-Iniciar-Painel','GlobalChase-Iniciar-Servidor')) {
  $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
  if ($task) { Write-Host ('Tarefa: ' + $task.TaskName + ' / ' + $task.State) }
}
foreach ($url in @('http://127.0.0.1:8088/GlobalChase/login.php','http://127.0.0.1:8088/painelglobalchase/login.php')) {
  try {
    $response = Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 10 -ErrorAction Stop
    Write-Host ($url + ' HTTP ' + $response.StatusCode)
  } catch { Write-Host ($url + ' sem resposta de sucesso') }
}
Write-Host 'FIM. Nenhuma senha foi lida. Nenhum servico ou configuracao foi alterado.'
