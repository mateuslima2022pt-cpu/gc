$ErrorActionPreference='Stop'
$auth='C:\GlobalChasePainel-v0.2.0\GlobalChase\includes\auth.php'
$text=[IO.File]::ReadAllText($auth)
$tag='/* gc-https-auth-proxy-v1 */'
if(!$text.Contains($tag)){
 $decl=[regex]::Match($text,'declare\s*\(\s*strict_types\s*=\s*1\s*\)\s*;')
 if(!$decl.Success){throw 'Arquivo de autenticacao diferente do esperado. Preservado.'}
 $code=@'
/* gc-https-auth-proxy-v1 */
$gcAuthProxyHost = strtolower(explode(':', $_SERVER['HTTP_HOST'] ?? '')[0]);
if (in_array($_SERVER['REMOTE_ADDR'] ?? '', ['127.0.0.1','::1'], true)
    && in_array($gcAuthProxyHost, ['gblprivategames.com','www.gblprivategames.com'], true)
    && ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https'
    && filter_var($_SERVER['HTTP_X_REAL_IP'] ?? '', FILTER_VALIDATE_IP)) {
    $_SERVER['HTTPS'] = 'on';
    $_SERVER['GC_VERIFIED_CLIENT_IP'] = $_SERVER['HTTP_X_REAL_IP'];
}
'@
 $text=$text.Insert($decl.Index+$decl.Length,[Environment]::NewLine+$code+[Environment]::NewLine)
 $temp=$auth+'.verify.php';$utf8=New-Object System.Text.UTF8Encoding($false)
 [IO.File]::WriteAllText($temp,$text,$utf8)
 & 'C:\php\php.exe' -l $temp
 $lint=$LASTEXITCODE
 Remove-Item -LiteralPath $temp -Force
 if($lint -ne 0){throw 'Validacao PHP falhou; original preservado.'}
 $backup='C:\GlobalChaseWeb\runtime\auth-https-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'.php.bak'
 Copy-Item -LiteralPath $auth -Destination $backup
 [IO.File]::WriteAllText($auth,$text,$utf8)
}
$headers=@{'Host'='gblprivategames.com';'X-Forwarded-Proto'='https';'X-Real-IP'='127.0.0.2'}
$check=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8089/GlobalChase/login.php' -Headers $headers -TimeoutSec 20
$cookie=[string]$check.Headers['Set-Cookie']
if($check.StatusCode -ne 200 -or $cookie -notmatch '(?i);\s*secure(?:;|$)'){throw 'O login ainda nao retornou cookie Secure. Envie esta mensagem.'}
Write-Host 'HTTPS DO PAINEL VALIDADO - COOKIE SECURE ATIVO'
Write-Host 'Abra https://gblprivategames.com/painelglobalchase/ e teste o login.'
Write-Host 'Nenhum servico foi reiniciado.'
