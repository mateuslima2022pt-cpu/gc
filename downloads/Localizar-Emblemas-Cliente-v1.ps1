param([string]$ClientRoot='C:\GrandChaseS2\03_Cliente')
$ErrorActionPreference='Stop'
Write-Host 'GLOBAL CHASE - LOCALIZAR RECURSOS DE EMBLEMAS (SOMENTE LEITURA)'
if(!(Test-Path -LiteralPath $ClientRoot -PathType Container)){throw 'Pasta do cliente nao encontrada.'}
$files=@()
foreach($folder in @('texture','stage')) {
 $path=Join-Path $ClientRoot $folder
 if(Test-Path -LiteralPath $path){$files+=@(Get-ChildItem -LiteralPath $path -Recurse -File -Filter '*.kom')}
}
$matchesFound=0
foreach($file in $files){
 $stream=$null;$reader=$null
 try{
  $stream=[IO.File]::Open($file.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
  $reader=New-Object IO.BinaryReader($stream)
  $header=$reader.ReadBytes(60)
  if($header.Length -ne 60 -or !([Text.Encoding]::ASCII.GetString($header).StartsWith('KOG GC TEAM MASSFILE V.0.2.'))){Write-Host ('FORMATO DIFERENTE: '+$file.FullName);continue}
  $count=[BitConverter]::ToUInt32($header,52)
  if($count -gt 100000 -or (60L+72L*$count) -gt $stream.Length){Write-Host ('INDICE INVALIDO: '+$file.FullName);continue}
  for($i=0;$i -lt $count;$i++){
   $entry=$reader.ReadBytes(72)
   if($entry.Length -ne 72){throw 'Indice incompleto.'}
   $name=([Text.Encoding]::ASCII.GetString($entry,0,60)).Split([char]0)[0]
   if($name -match '(?i)guild|mark|shield|shild|crest|emblem'){
    Write-Host ($file.FullName+' -> '+$name)
    $matchesFound++
   }
  }
 }catch{Write-Host ('NAO FOI POSSIVEL LER: '+$file.FullName)}
 finally{if($null -ne $reader){$reader.Dispose()}elseif($null -ne $stream){$stream.Dispose()}}
}
Write-Host ('PACOTES LIDOS: '+$files.Count+' | REFERENCIAS ENCONTRADAS: '+$matchesFound)
Write-Host 'FIM. Nenhum arquivo foi extraido ou alterado; jogo e painel preservados.'
