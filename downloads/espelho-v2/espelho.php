<?php
declare(strict_types=1);
require_once dirname(__DIR__).'/includes/game.php';
require_once dirname(__DIR__).'/includes/mirror-character.php';
gc_require_player();
$error='';$character=null;$equipment=[];$player=null;$type=0;$info=['Personagem','elesis'];
try {
    $type=gc_mirror_char_type($_GET['char']??'0');
    $info=gc_character_catalog()[$type];
    $player=gc_profile((int)$_SESSION['gc_login_uid']);
    $character=gc_mirror_owned_character($player['characters'],$type);
    if(!$character){http_response_code(404);$error='Este personagem não está disponível nesta conta.';}
    else {
        // Account identity always comes from the authenticated session; only owned types 0-5.
        $stmt=db()->prepare('SELECT e.ItemID,e.ItemType,g.GoodsName,g.Kind FROM dbo.GEIEquipItem AS e LEFT JOIN dbo.GoodsInfoList AS g ON g.GoodsID=e.ItemID WHERE e.LoginUID=? AND e.CharType=? ORDER BY g.Kind,e.ItemID,e.ItemUID');
        $stmt->execute([(int)$_SESSION['gc_login_uid'],$type]);
        $equipment=$stmt->fetchAll();
    }
} catch(InvalidArgumentException $e) {http_response_code(404);$error=$e->getMessage();} catch(Throwable $e) {error_log('[GlobalChase mirror] '.get_class($e));$error='Não foi possível carregar os equipamentos agora. Tente novamente em instantes.';}
$logo=trim(file_get_contents(dirname(__DIR__).'/assets/logo-path.txt'));
?>
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Global Chase · Espelho · <?=gc_e($info[0])?></title><link rel="stylesheet" href="/GlobalChase/assets/panel.css"><link rel="stylesheet" href="/GlobalChase/assets/espelho.css?v=1"></head><body>
<header class="top"><div class="topin"><img class="logo" src="<?=gc_e($logo)?>" alt="Global Chase"><div class="topright"><span><?=gc_e($_SESSION['gc_login'])?></span><a class="btn" href="/GlobalChase/jogador/dashboard.php">Voltar ao painel</a></div></div></header>
<main class="mirror-page"><div class="hero metal"><div class="kicker">Seu personagem</div><h1>Espelho · <?=gc_e($info[0])?></h1><p class="muted">Confira os equipamentos do último estado salvo no jogo.</p></div>
<?php if($error!==''):?><div class="message error" role="alert"><?=gc_e($error)?></div><?php endif;?>
<?php if($character):?><div class="mirror-layout"><section class="mirror-stage metal" aria-label="Referência visual de <?=gc_e($info[0])?>"><h2><?=gc_e($info[0])?></h2><div class="mirror-metadata"><span>Nível <?=gc_e($character['Level'])?></span><span>Classe <?=gc_e($character['Promotion'])?></span></div><div class="mirror-reference"><img src="/GlobalChase/assets/characters/<?=gc_e($info[1])?>.png" alt="Ilustração de referência de <?=gc_e($info[0])?>, sem representar os equipamentos atuais"></div><p class="mirror-caption">Ilustração de referência</p><p class="muted">O retrato é ilustrativo. A lista ao lado mostra os equipamentos salvos do personagem.</p></section>
<section class="card metal mirror-equipment"><div class="mirror-list-heading"><h2>Equipamentos salvos</h2><span><?=count($equipment)?> item(ns)</span></div>
<?php if($equipment):?><ul><?php foreach($equipment as $item):?><li><span class="mirror-gem" aria-hidden="true"></span><strong><?=gc_e(trim((string)($item['GoodsName']??''))?:'Item sem descrição disponível')?></strong></li><?php endforeach;?></ul><?php elseif($error===''):?><p class="muted">Nenhum equipamento deste personagem foi encontrado no último registro salvo.</p><?php endif;?>
<div class="mirror-refresh"><p class="muted">Após trocar os equipamentos, saia normalmente do jogo para salvar e atualize esta página.</p><a class="btn" href="/GlobalChase/jogador/espelho.php?char=<?=$type?>">Atualizar equipamentos</a></div></section></div><?php endif;?>
<footer class="footer">GLOBAL CHASE · PAINEL DO JOGADOR</footer></main></body></html>
