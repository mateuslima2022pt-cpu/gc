param([string]$Painel='C:\GlobalChasePainel-v0.2.0',[string]$PhpPath='C:\php\php.exe')
$ErrorActionPreference='Stop'
$target=Join-Path $Painel 'GlobalChase\jogador\comprar-cash.php'
if (!(Test-Path -LiteralPath $target)) { throw 'Pagina Comprar Cash nao encontrada.' }
if (!(Test-Path -LiteralPath $PhpPath)) { throw 'PHP nao encontrado. Informe -PhpPath.' }
$content=[IO.File]::ReadAllText($target)
if (!$content.Contains('id="cash-currency"')) { throw 'Instale primeiro a atualizacao BRL / EUR / USD.' }
if ($content.Contains('id="cash-auto-summary"')) { Write-Host 'Troca automatica ja instalada. Atualize a pagina com Ctrl + F5.'; exit 0 }
if (!$content.Contains('</body>')) { throw 'Formato da pagina nao reconhecido. Nenhum arquivo alterado.' }
$script=@'
<script id="cash-auto-summary">
(function () {
  'use strict';
  var currency = document.getElementById('cash-currency');
  if (!currency || !currency.form) return;
  var form = currency.form;
  var pending = false;
  function updateSummary() {
    if (pending) return;
    pending = true;
    if (typeof form.requestSubmit === 'function') {
      form.requestSubmit();
      pending = false;
    } else {
      HTMLFormElement.prototype.submit.call(form);
    }
  }
  currency.addEventListener('change', updateSummary);
  form.querySelectorAll('input[name="package"]').forEach(function (radio) {
    radio.addEventListener('change', updateSummary);
  });
}());
</script>
'@
$content=$content.Replace('Escolha a moeda e pressione Atualizar resumo. A quantidade de Cash do pacote permanece igual.','Ao alterar a moeda ou o pacote, os valores e o resumo serao atualizados automaticamente. A quantidade de Cash do pacote permanece igual.')
$content=$content.Replace('</body>',($script+"`r`n</body>"))
$temp=Join-Path (Split-Path -Parent $target) ('cash-fix-'+[guid]::NewGuid().ToString('N')+'.php')
try {
 [IO.File]::WriteAllText($temp,$content,[Text.UTF8Encoding]::new($false))
 & $PhpPath -l $temp
 if ($LASTEXITCODE -ne 0) { throw 'Validacao PHP falhou. Pagina original preservada.' }
 $backupDir=Join-Path 'C:\ProgramData\GlobalChasePanel\backups' ('cash-auto-'+[guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
 $backup=Join-Path $backupDir 'comprar-cash.php'
 Copy-Item -LiteralPath $target -Destination $backup
 [IO.File]::Replace($temp,$target,(Join-Path $backupDir 'comprar-cash.replace.php'),$true)
 Write-Host 'TROCA AUTOMATICA DE MOEDA E PACOTE INSTALADA'
 Write-Host 'Atualize Comprar Cash com Ctrl + F5 e escolha EUR ou USD.'
 Write-Host 'Precos e resumo sao recalculados no servidor. Pagamentos continuam desativados.'
 Write-Host ('Backup: '+$backup)
} finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force } }
