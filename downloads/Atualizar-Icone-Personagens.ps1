param([string]$Painel='C:\GlobalChasePainel-v0.2.0')
$ErrorActionPreference='Stop'
$target=Join-Path $Painel 'GlobalChase\assets\celestial\celestial-panel.css'
if(!(Test-Path -LiteralPath $target)){throw 'Instale primeiro o tema Reino Celeste.'}
$content=[IO.File]::ReadAllText($target)
if($content.Contains('gpg-characters-emoji-v1')){Write-Host 'Icone de personagens ja instalado. Atualize com Ctrl + F5.';exit 0}
$css=@'
/* gpg-characters-emoji-v1 */
.gpg-celestial .stat:nth-child(4):before{content:"\1F465";background:none;font-family:"Segoe UI Emoji","Apple Color Emoji","Noto Color Emoji",sans-serif;font-size:39px;font-weight:400;line-height:1;letter-spacing:0;display:flex;align-items:center;justify-content:center;color:inherit;text-shadow:none;filter:drop-shadow(0 2px 5px #73baff88);transform-origin:center}
.gpg-celestial .stat:nth-child(4):hover:before{animation:gpgCharactersGreet .7s ease-in-out;filter:drop-shadow(0 0 9px #a0d7ffbb)}
@keyframes gpgCharactersGreet{0%,100%{transform:translateY(0) scale(1)}40%{transform:translateY(-4px) scale(1.1)}75%{transform:translateY(0) scale(1.05)}}
@media(max-width:760px){.gpg-celestial .stat:nth-child(4):before{font-size:33px}}
@media(prefers-reduced-motion:reduce){.gpg-celestial .stat:nth-child(4):before{animation:none!important;transform:none!important}}

'@
$backup=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('personagens-emoji-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup|Out-Null
Copy-Item -LiteralPath $target -Destination (Join-Path $backup 'celestial-panel.css')
$temp=Join-Path (Split-Path -Parent $target) ('emoji-stage-'+[guid]::NewGuid().ToString('N')+'.css')
try{[IO.File]::WriteAllText($temp,($content+"`r`n"+$css),[Text.UTF8Encoding]::new($false));[IO.File]::Replace($temp,$target,(Join-Path $backup 'celestial-panel.replace.css'),$true)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
Write-Host 'ICONE DE PERSONAGENS ATUALIZADO. Atualize o painel com Ctrl + F5.'
Write-Host 'Botoes e idiomas preservados. Alteracao somente no CSS.'
Write-Host ('Backup: '+$backup)
