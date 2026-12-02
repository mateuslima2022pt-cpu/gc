$ErrorActionPreference='Stop'
Write-Host 'GLOBAL CHASE - AUDITORIA DE GUILDAS SOMENTE LEITURA'
$private=[IO.File]::ReadAllText('C:\ProgramData\GlobalChasePanel\config.private.json')|ConvertFrom-Json
$b=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$b['Data Source']=[string]$private.db.server;$b['Initial Catalog']=[string]$private.db.database;$b['Integrated Security']=$true;$b['Encrypt']=$true;$b['TrustServerCertificate']=$true;$b['Connect Timeout']=10
$c=New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString)
try{
 $c.Open()
 $queries=@(
  @{title='COLUNAS E VALORES PADRAO';sql=@'
SELECT t.name AS TableName,c.name AS ColumnName,ty.name AS DataType,c.max_length AS MaxLength,c.is_nullable AS Nullable,c.is_identity AS IsIdentity,ISNULL(d.definition,'') AS DefaultValue
FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id LEFT JOIN sys.default_constraints d ON d.object_id=c.default_object_id
WHERE t.name LIKE '%Guild%' OR t.name='Notice'
ORDER BY t.name,c.column_id;
'@},
  @{title='PROCEDURES E FUNCOES';sql=@'
SELECT o.name AS ObjectName,o.type_desc AS ObjectType,p.parameter_id AS ParameterID,p.name AS ParameterName,TYPE_NAME(p.user_type_id) AS ParameterType,p.max_length AS MaxLength,p.is_output AS IsOutput
FROM sys.objects o LEFT JOIN sys.parameters p ON p.object_id=o.object_id
WHERE o.type IN('P','FN','IF','TF') AND(o.name LIKE '%guild%' OR o.name LIKE '%mark2int%' OR o.name LIKE '%int2mark%')
ORDER BY o.name,p.parameter_id;
'@},
  @{title='REGRAS DE CRIACAO E EMBLEMA';sql=@'
SELECT TOP 12 o.name AS ObjectName,m.definition AS Definition
FROM sys.objects o JOIN sys.sql_modules m ON m.object_id=o.object_id
WHERE o.name IN('up_create_guild','up_mark2int','up_int2mark')
 OR(o.type IN('P','FN') AND o.name LIKE '%guild%' AND (o.name LIKE '%mark%' OR o.name LIKE '%emblem%' OR (m.definition LIKE '%UPDATE%GuildInfo%Mark%')))
ORDER BY CASE WHEN o.name='up_create_guild' THEN 0 ELSE 1 END,o.name;
'@},
  @{title='INDICES';sql=@'
SELECT t.name AS TableName,i.name AS IndexName,i.is_unique AS IsUnique,c.name AS ColumnName
FROM sys.tables t JOIN sys.indexes i ON i.object_id=t.object_id JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id JOIN sys.columns c ON c.object_id=t.object_id AND c.column_id=ic.column_id
WHERE t.name IN('GuildInfo','GuildUser','GuildUserState') ORDER BY t.name,i.name,ic.key_ordinal;
'@}
 )
 foreach($query in $queries){
  Write-Host ('=== '+$query.title+' ===')
  $command=$c.CreateCommand();$command.CommandText=$query.sql;$command.CommandTimeout=20
  $r=$command.ExecuteReader()
  try{
   while($r.Read()){
    $values=New-Object System.Collections.Generic.List[string]
    for($i=0;$i -lt $r.FieldCount;$i++){
     $value=if($r.IsDBNull($i)){''}else{[string]$r.GetValue($i)}
     if($r.GetName($i) -eq 'Definition'){$value=[regex]::Replace($value,'[\r\n\t]+',' ');if($value.Length -gt 16000){$value=$value.Substring(0,16000)+' [TRUNCADO]'}}
     [void]$values.Add($r.GetName($i)+'='+$value)
    }
    Write-Host ($values -join ' | ')
   }
  }finally{$r.Dispose()}
 }
}finally{$c.Dispose()}
Write-Host 'FIM. Nenhuma guilda, emblema, GP, saldo ou permissao foi alterado. Nenhuma senha foi exibida.'
