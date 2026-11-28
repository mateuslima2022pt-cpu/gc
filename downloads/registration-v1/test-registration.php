<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli')exit(1);
require $argv[1].'/GlobalChase/includes/game.php';
$pdo=db();$login='gcprobe_'.bin2hex(random_bytes(5));
try{
 $pdo->beginTransaction();
 $s=$pdo->prepare('EXEC dbo.PanelRegisterAccount @strLogin_=?,@strPassword_=?,@email=?');
 $s->execute([$login,md5(bin2hex(random_bytes(24))),'probe@example.invalid']);
 $result=gc_proc_result($s);$s->closeCursor();
 if((int)($result[0]??-1)!==0)throw new RuntimeException('Retorno inesperado da procedure.');
 $s=$pdo->prepare('SELECT LoginUID,gamePoint FROM dbo.Users WHERE Login=?');$s->execute([$login]);$user=$s->fetch();$s->closeCursor();
 if(!$user||(int)$user['gamePoint']!==500)throw new RuntimeException('GP inicial incorreto.');
 $s=$pdo->prepare('SELECT CharType,Level,Exp,Promotion FROM dbo.Characters WHERE Login=? ORDER BY CharType');$s->execute([$login]);$chars=$s->fetchAll();$s->closeCursor();
 if(count($chars)!==3)throw new RuntimeException('Quantidade de personagens incorreta.');
 foreach($chars as $i=>$c)if((int)$c['CharType']!==$i||(int)$c['Level']!==1||(int)$c['Promotion']!==0||(int)$c['Exp']!==2020)throw new RuntimeException('Personagens iniciais incorretos.');
 foreach([['SELECT Cash FROM dbo.CashUsers WHERE Login=?',$login],['SELECT VCPoint FROM dbo.VCGAVirtualCash WHERE LoginUID=?',$user['LoginUID']]] as [$sql,$id]){$s=$pdo->prepare($sql);$s->execute([$id]);$rows=$s->fetchAll(PDO::FETCH_COLUMN);$s->closeCursor();if(count($rows)!==1||(int)$rows[0]!==0)throw new RuntimeException('Cash inicial incorreto.');}
 $pdo->rollBack();
 $s=$pdo->prepare('SELECT COUNT(*) FROM dbo.Users WHERE Login=?');$s->execute([$login]);if((int)$s->fetchColumn()!==0)throw new RuntimeException('Rollback de teste nao confirmado.');
 echo "TESTE DE CADASTRO OK: 3 personagens, nivel 1, Promotion 0, GP 500 e Cash 0.\nConta temporaria revertida.\n";
}catch(Throwable $e){if($pdo->inTransaction())$pdo->rollBack();fwrite(STDERR,'FALHA NO TESTE: '.$e->getMessage().PHP_EOL);exit(1);}
