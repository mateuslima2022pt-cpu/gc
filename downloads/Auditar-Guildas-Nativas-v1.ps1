param(
 [string]$ServerRoot='C:\GrandChaseS2\02_Codigo_Servidor',
 [string]$ClientRoot='C:\GrandChaseS2\03_Cliente',
 [string]$Login='ikki6'
)
$ErrorActionPreference='Stop'
Write-Host 'GLOBAL CHASE - GUILDAS NATIVAS - SOMENTE LEITURA'
Write-Host '=== REQUISITOS DA CONTA ==='
$c=$null
try{
 $private=[IO.File]::ReadAllText('C:\ProgramData\GlobalChasePanel\config.private.json')|ConvertFrom-Json
 $b=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
 $b['Data Source']=[string]$private.db.server
 $b['Initial Catalog']=[string]$private.db.database
 $b['Integrated Security']=$true
 $b['Encrypt']=$true
 $b['TrustServerCertificate']=$true
 $b['Connect Timeout']=10
 $c=New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString)
 $c.Open()
 $cmd=$c.CreateCommand()
 $cmd.CommandTimeout=15
 $cmd.CommandText=@'
SELECT u.Login,u.GamePoint,
 COALESCE((SELECT MAX(ch.[Level]) FROM dbo.Characters ch WHERE ch.Login=u.Login),-1) AS MaxLevel,
 CASE WHEN EXISTS(SELECT 1 FROM dbo.GuildUser gu WHERE gu.Login=u.Login) THEN 1 ELSE 0 END AS HasGuild
FROM dbo.Users u WHERE u.Login=@login;
'@
 [void]$cmd.Parameters.Add('@login',[System.Data.SqlDbType]::NVarChar,20)
 $cmd.Parameters['@login'].Value=$Login
 $r=$cmd.ExecuteReader()
 try{
  if($r.Read()){
   Write-Host ('Conta='+[string]$r['Login']+' | GP='+[string]$r['GamePoint']+' | MaiorNivel='+[string]$r['MaxLevel']+' | TemGuilda='+[string]$r['HasGuild'])
   $eligible=([int]$r['GamePoint'] -ge 40000 -and [int]$r['MaxLevel'] -ge 30 -and [int]$r['HasGuild'] -eq 0)
   Write-Host ('Requisitos da procedure atual (40000 GP, nivel 30, sem guilda): '+$eligible)
  }else{Write-Host 'Conta nao encontrada.'}
 }finally{$r.Dispose()}
}catch{Write-Host 'Nao foi possivel consultar os requisitos SQL; detalhes privados omitidos.'}
finally{if($null -ne $c){$c.Dispose()}}

Write-Host '=== REFERENCIAS NOS EXECUTAVEIS (SEM EXECUTAR) ==='
$paths=@(
 (Join-Path $ClientRoot 'main.exe'),
 (Join-Path $ServerRoot 'GameServer\GameServer.exe'),
 (Join-Path $ServerRoot 'CenterServer\CenterServer.exe'),
 (Join-Path $ServerRoot 'MsgServer\MsgServer.exe')
)
foreach($path in $paths){
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){Write-Host ('AUSENTE: '+$path);continue}
 try{
  $bytes=[IO.File]::ReadAllBytes($path)
  $tokens=New-Object 'System.Collections.Generic.HashSet[string]'
  foreach($enc in @([Text.Encoding]::ASCII,[Text.Encoding]::Unicode)){
   $body=$enc.GetString($bytes)
   foreach($m in [regex]::Matches($body,'(?:DB_EVENT_|EVENT_|EMS_|ENU_)[A-Z0-9_]{0,80}GUILD[A-Z0-9_]{0,80}')){
    [void]$tokens.Add($m.Value)
   }
  }
  $sha=[Security.Cryptography.SHA256]::Create()
  try{$hash=([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
  Write-Host ('EXECUTAVEL: '+$path+' | SHA256='+$hash+' | Referencias='+$tokens.Count)
  $tokens | Sort-Object | ForEach-Object {Write-Host $_}
  $bytes=$null;$body=$null
 }catch{Write-Host ('Leitura indisponivel: '+$path)}
}
Write-Host '=== CODIGO E CHAVES DE CONFIGURACAO ==='
if(Test-Path -LiteralPath $ServerRoot -PathType Container){
 $files=@(Get-ChildItem -LiteralPath $ServerRoot -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
  $_.Extension -in @('.cpp','.h','.hpp','.lua','.ini','.cfg') -and $_.Length -le 5MB -and
  $_.FullName -notmatch '(?i)[\\/](logs?|backups?|private|\.git)[\\/]' -and
  $_.Name -notmatch '(?i)private|secret|password|credential'
 } | Select-Object -First 10000)
 Write-Host ('Arquivos C++ encontrados: '+@($files|Where-Object {$_.Extension -in @('.cpp','.h','.hpp')}).Count)
 $reported=0
 foreach($file in $files){
  if($reported -ge 100){Write-Host 'Limite de 100 referencias atingido.';break}
  try{
   $lines=[IO.File]::ReadAllLines($file.FullName)
   for($i=0;$i -lt $lines.Length;$i++){
    $names=@([regex]::Matches($lines[$i],'\b[A-Za-z_][A-Za-z0-9_]*(?:Guild|GUILD)[A-Za-z0-9_]*\b|\b(?:Guild|GUILD)[A-Za-z0-9_]*\b|\b(?:ServiceType|ServiceFlag|ServiceFlags|m_dwServiceType)\b')|ForEach-Object {$_.Value}|Select-Object -Unique)
    if($names.Count -gt 0){
     Write-Host ($file.FullName+':'+($i+1)+' | Identificadores: '+($names -join ', '))
     $reported++
     if($reported -ge 100){break}
    }
   }
  }catch{Write-Host ('Leitura indisponivel: '+$file.FullName)}
 }
}
Write-Host 'FIM. Nenhuma configuracao, guilda, GP ou saldo foi alterado. Nenhum processo foi iniciado ou reiniciado. Nenhuma senha foi exibida.'
