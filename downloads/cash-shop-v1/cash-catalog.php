<?php
declare(strict_types=1);
function gc_cash_packages(): array {
 return [
  'cash500'=>['price_cents'=>1000,'cash'=>500],
  'cash1000'=>['price_cents'=>2000,'cash'=>1000],
  'cash3000'=>['price_cents'=>5000,'cash'=>3000],
  'cash7000'=>['price_cents'=>10000,'cash'=>7000],
  'cash40000'=>['price_cents'=>50000,'cash'=>40000],
  'cash100000'=>['price_cents'=>100000,'cash'=>100000],
 ];
}
function gc_cash_quote(string $package,string $coupon): array {
 $catalog=gc_cash_packages();
 if(!isset($catalog[$package]))throw new InvalidArgumentException('Selecione um pacote disponível.');
 $normalized=strtoupper(strtr(trim($coupon),['ç'=>'c','Ç'=>'C']));
 if($normalized!==''&&$normalized!=='LANCAMENTO20')throw new InvalidArgumentException('Cupom não reconhecido. Confira o código informado.');
 $p=$catalog[$package];$p['id']=$package;$p['coupon']=$normalized===''?'':'LANÇAMENTO20';
 $p['bonus_percent']=$normalized===''?0:20;
 $p['bonus_cash']=intdiv($p['cash']*$p['bonus_percent'],100);
 $p['total_cash']=$p['cash']+$p['bonus_cash'];
 // Quote only. First-purchase eligibility must be rechecked when a verified payment is fulfilled.
 return $p;
}
function gc_cash_brl(int $cents): string {return 'R$ '.number_format($cents/100,2,',','.');}
