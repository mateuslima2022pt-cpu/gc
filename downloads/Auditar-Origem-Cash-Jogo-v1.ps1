$ErrorActionPreference='Stop'
Write-Host 'AUDITORIA SOMENTE LEITURA - ORIGEM DO CASH NO JOGO'
$config=[IO.File]::ReadAllText('C:\ProgramData\GlobalChasePanel\config.private.json')|ConvertFrom-Json
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source']=[string]$config.db.server
$builder['Initial Catalog']=[string]$config.db.database
$builder['Integrated Security']=$true
$builder['Encrypt']=$true
$builder['TrustServerCertificate']=$true
$builder['Connect Timeout']=10
$connection=New-Object System.Data.SqlClient.SqlConnection($builder.ConnectionString)
try{
 $connection.Open()
 $command=$connection.CreateCommand()
 $command.CommandText=@'
SELECT p.name AS procedure_name,
 CASE WHEN m.definition LIKE '%CashUsers%' THEN 1 ELSE 0 END AS cashusers_reference,
 CASE WHEN m.definition LIKE '%VCGAVirtualCash%' OR m.definition LIKE '%VCPoint%' THEN 1 ELSE 0 END AS virtualcash_reference
FROM sys.procedures p
JOIN sys.sql_modules m ON m.object_id=p.object_id
WHERE m.definition LIKE '%CashUsers%' OR m.definition LIKE '%VCGAVirtualCash%' OR m.definition LIKE '%VCPoint%'
ORDER BY p.name;
'@
 $table=New-Object System.Data.DataTable
 $adapter=New-Object System.Data.SqlClient.SqlDataAdapter($command)
 [void]$adapter.Fill($table)
 $targets=@(
  'C:\GrandChaseS2\02_Codigo_Servidor\GameServer\GameServer.exe',
  'C:\GrandChaseS2\02_Codigo_Servidor\CashServer\CashServer.exe',
  'C:\GrandChaseS2\02_Codigo_Servidor\CenterServer\CenterServer.exe'
 )
 foreach($target in $targets){
  if(!(Test-Path -LiteralPath $target)){Write-Host ('Executavel nao encontrado: '+$target);continue}
  $bytes=[IO.File]::ReadAllBytes($target)
  $ascii=[Text.Encoding]::ASCII.GetString($bytes)
  $unicode=[Text.Encoding]::Unicode.GetString($bytes)
  $matched=0
  Write-Host ('EXECUTAVEL: '+[IO.Path]::GetFileName($target))
  foreach($row in $table.Rows){
   $name=[string]$row.procedure_name
   if($ascii.IndexOf($name,[StringComparison]::OrdinalIgnoreCase) -ge 0 -or $unicode.IndexOf($name,[StringComparison]::OrdinalIgnoreCase) -ge 0){
    $matched++
    Write-Host ('PROCEDURE '+$name+' | CashUsers='+$row.cashusers_reference+' | VCGAVirtualCash='+$row.virtualcash_reference)
   }
  }
  foreach($term in @('CashUsers','VCGAVirtualCash','VCPoint')){
   $found=$ascii.IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -ge 0 -or $unicode.IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -ge 0
   Write-Host ('Referencia direta '+$term+': '+$found)
  }
  Write-Host ('Procedures encontradas no executavel: '+$matched)
  $bytes=$null;$ascii=$null;$unicode=$null
 }
 Write-Host 'CATALOGO SQL - procedures que referenciam saldos:'
 foreach($row in $table.Rows){Write-Host ([string]$row.procedure_name+' | CashUsers='+$row.cashusers_reference+' | VCGAVirtualCash='+$row.virtualcash_reference)}
 if(!$table.Rows.Count){Write-Host 'Nenhuma definicao visivel. Nao foi possivel concluir a origem por metadados.'}
}finally{$connection.Dispose()}
Write-Host 'FIM. Nenhum saldo, permissao SQL, arquivo do jogo ou pagamento foi alterado.'
Write-Host 'Envie somente este relatorio; nenhuma senha foi exibida.'
