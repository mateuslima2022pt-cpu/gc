$ErrorActionPreference='Stop'
$root='C:\GlobalChaseWeb\site'
$login='http://127.0.0.1:8088/GlobalChase/login.php'
$r=Invoke-WebRequest -UseBasicParsing -Uri $login -TimeoutSec 10
if($r.StatusCode -ne 200 -or $r.Content -notmatch 'type=["'']password'){throw 'O login direto nao respondeu como esperado. Nenhum arquivo foi alterado.'}
$app=Join-Path $root 'app.js'
$source=[IO.File]::ReadAllText($app)
$marker='function authModal(register=false){'
if(!$source.Contains($marker)){throw 'Funcao de login nao encontrada. Arquivos preservados.'}
$tag='/* gc-local-panel-direct-v1 */'
if($source.Contains($tag)){Write-Host 'Correcao ja aplicada. Pressione Ctrl+F5 no navegador.';exit 0}
$backup=Join-Path 'C:\GlobalChaseWeb\runtime' ('links-backup-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backup|Out-Null
$utf8=New-Object System.Text.UTF8Encoding($false)
$patch=$marker+$tag+"if(!register&&location.hostname==='127.0.0.1'&&location.port==='8090'){location.href='http://127.0.0.1:8088/GlobalChase/login.php';return;}"
Copy-Item -LiteralPath $app -Destination (Join-Path $backup 'app.js')
[IO.File]::WriteAllText($app,$source.Replace($marker,$patch),$utf8)
$index=Join-Path $root 'index.html'
Copy-Item -LiteralPath $index -Destination (Join-Path $backup 'portal-index.html')
$html=[IO.File]::ReadAllText($index).Replace('href="/painelglobalchase/"','href="'+$login+'"')
[IO.File]::WriteAllText($index,$html,$utf8)
$company=Join-Path $root 'company.js'
if(Test-Path -LiteralPath $company){
 Copy-Item -LiteralPath $company -Destination (Join-Path $backup 'company.js')
 $js=[IO.File]::ReadAllText($company).Replace("location.replace('/painelglobalchase/')","location.replace('"+$login+"')")
 [IO.File]::WriteAllText($company,$js,$utf8)
}
foreach($section in @('globalchase','globalchase\noticias','globalchase\informacoes','globalchase\ranking')){
 $path=Join-Path $root ($section+'\index.html')
 if(Test-Path -LiteralPath $path){
  $safe=$section.Replace('\','-')+'-index.html'
  Copy-Item -LiteralPath $path -Destination (Join-Path $backup $safe)
  $html=[IO.File]::ReadAllText($path)
  $html=[regex]::Replace($html,'/app\.js\?v=[^"''\s<>]+','/app.js?v=local-panel-direct-v1')
  [IO.File]::WriteAllText($path,$html,$utf8)
 }
}
Write-Host 'LINKS DE LOGIN ATUALIZADOS'
Write-Host ('Entrar e Area do jogador: '+$login)
Write-Host 'Abra http://127.0.0.1:8090/ e pressione Ctrl+F5.'
Write-Host ('Backup: '+$backup)
Write-Host 'Ajuste exclusivo do teste local. Nenhum processo foi reiniciado.'
