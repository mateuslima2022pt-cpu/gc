param([string]$Painel='C:\GlobalChasePainel-v0.2.0')
$ErrorActionPreference='Stop'
$target=Join-Path $Painel 'GlobalChase\assets\celestial\celestial-panel.css'
if(!(Test-Path -LiteralPath $target)){throw 'Instale primeiro o tema Reino Celeste.'}
$content=[IO.File]::ReadAllText($target)
if($content.Contains('gpg-celestial-emojis-v1')){Write-Host 'Emojis ja instalados. Atualize com Ctrl + F5.';exit 0}
$css=@'
/* gpg-celestial-emojis-v1 */
.gpg-celestial .nav a:before{display:inline-flex;align-items:center;justify-content:center;flex:0 0 32px;width:32px;height:34px;font-family:"Segoe UI Emoji","Apple Color Emoji","Noto Color Emoji",sans-serif;font-size:26px;font-weight:400;line-height:1;text-shadow:none;color:inherit;filter:drop-shadow(0 2px 4px #070c3f88);transform-origin:center;transition:transform .22s,filter .22s}
.gpg-celestial .nav a:nth-child(1):before{content:"\1F3F0";font-size:26px}
.gpg-celestial .nav a:nth-child(2):before{content:"\1F9D9";font-size:26px}
.gpg-celestial .nav a:nth-child(3):before{content:"\1F4B0";font-size:26px}
.gpg-celestial .nav a:nth-child(4):before{content:"\1F6E1\FE0F";font-size:26px}
.gpg-celestial .nav a:nth-child(5):before{content:"\1F451";font-size:26px}
.gpg-celestial .nav a.active:before{animation:gpgEmojiFloat 3.2s ease-in-out infinite;filter:drop-shadow(0 0 7px #89d7ff99)}
.gpg-celestial .nav a:hover:before,.gpg-celestial .nav a:focus-visible:before{animation:gpgEmojiGreet .7s ease-in-out;filter:drop-shadow(0 0 8px #f4d28d99)}
@keyframes gpgEmojiFloat{0%,100%{transform:translateY(0)}50%{transform:translateY(-3px)}}
@keyframes gpgEmojiGreet{0%,100%{transform:scale(1) rotate(0)}35%{transform:scale(1.16) rotate(-7deg)}70%{transform:scale(1.12) rotate(6deg)}}
@media(max-width:760px){.gpg-celestial .nav a:before{display:inline-flex;flex-basis:26px;width:26px;height:28px}.gpg-celestial .nav a:nth-child(n):before{font-size:23px}.gpg-celestial .nav a{gap:8px}}
@media(prefers-reduced-motion:reduce){.gpg-celestial .nav a:before{animation:none!important;transition:none!important;transform:none!important}}
'@
$backup=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('emojis-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup|Out-Null
Copy-Item -LiteralPath $target -Destination (Join-Path $backup 'celestial-panel.css')
$temp=Join-Path (Split-Path -Parent $target) ('emoji-stage-'+[guid]::NewGuid().ToString('N')+'.css')
try{[IO.File]::WriteAllText($temp,($content+"`r`n"+$css),[Text.UTF8Encoding]::new($false));[IO.File]::Replace($temp,$target,(Join-Path $backup 'celestial-panel.replace.css'),$true)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
Write-Host 'EMOJIS DO MENU INSTALADOS. Atualize o painel com Ctrl + F5.'
Write-Host 'Botoes e idiomas preservados. Alteracao somente no CSS.'
Write-Host ('Backup: '+$backup)
