$ErrorActionPreference='Stop'
$css='C:\GlobalChasePainel-v0.2.0\GlobalChase\assets\shop-visual-v1.css'
if(!(Test-Path -LiteralPath $css)){throw 'Estilo da loja nao encontrado. Nenhum arquivo alterado.'}
$text=[IO.File]::ReadAllText($css)
if($text.Contains('gc-shop-heading-contrast-v1')){Write-Host 'Destaque ja aplicado. Pressione Ctrl+F5.';exit 0}
$backup='C:\GlobalChaseWeb\runtime\shop-contrast-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'.css'
Copy-Item -LiteralPath $css -Destination $backup
$extra=@'

/* gc-shop-heading-contrast-v1 */
body[data-gc-shop="1"] .cash-page>.hero{
 max-width:860px;
 width:100%;
 min-height:0;
 margin:10px auto 28px;
 padding:23px 30px;
 background:linear-gradient(135deg,rgba(17,21,59,.96),rgba(32,25,66,.94));
 border:1px solid rgba(233,203,139,.75);
 border-radius:12px;
 box-shadow:inset 0 0 0 3px rgba(201,170,112,.08),0 8px 25px rgba(5,7,30,.4);
 text-align:center;
 backdrop-filter:blur(10px);
}
body[data-gc-shop="1"] .cash-page>.hero .kicker{
 color:#ffe6a5;
 opacity:1;
 font:700 clamp(23px,2.1vw,30px)/1.3 Georgia,serif;
 letter-spacing:.02em;
 text-shadow:0 2px 3px #090b29;
 margin:0 0 10px;
}
body[data-gc-shop="1"] .cash-page>.hero p.muted{
 color:#f2efff;
 opacity:1;
 font:400 16px/1.65 Arial,sans-serif;
 text-shadow:none;
 margin:0 auto;
 max-width:680px;
}
@media(max-width:600px){
 body[data-gc-shop="1"] .cash-page>.hero{padding:21px 18px;margin:10px auto 24px}
}
'@
$utf8=New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($css,$text+$extra,$utf8)
$shop='C:\GlobalChasePainel-v0.2.0\GlobalChase\jogador\comprar-cash.php'
if(Test-Path -LiteralPath $shop){
 $html=[IO.File]::ReadAllText($shop)
 Copy-Item -LiteralPath $shop -Destination ($backup+'.php.bak')
 $html=$html.Replace('/GlobalChase/assets/shop-visual-v1.css"','/GlobalChase/assets/shop-visual-v1.css?v=contrast-1"')
 [IO.File]::WriteAllText($shop,$html,$utf8)
}
Write-Host 'TITULO E DESCRICAO DA LOJA DESTACADOS'
Write-Host 'Atualize a pagina com Ctrl+F5. Nenhum servico foi reiniciado.'
Write-Host ('Backup: '+$backup)
