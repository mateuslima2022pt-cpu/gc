<?php
declare(strict_types=1);
function gc_cash_currency(mixed $currency): string {
 if(!is_string($currency)||!in_array($currency,['BRL','EUR','USD'],true))throw new InvalidArgumentException('Escolha BRL, EUR ou USD.');return $currency;
}
function gc_cash_valid_fx(array $fx,int $now): array {
 if(($fx['base']??'')!=='BRL'||($fx['source']??'')!=='ExchangeRate-API'||!is_int($fx['updated_at']??null))throw new RuntimeException('Dados de câmbio indisponíveis.');
 if($fx['updated_at']>$now+300||$now-$fx['updated_at']>172800)throw new RuntimeException('Cotação indisponível ou desatualizada.');
 foreach(['EUR','USD'] as $code){$r=$fx['rates'][$code]??null;if(!is_string($r)||!preg_match('/\A(?:0|[1-9][0-9]{0,2})\.[0-9]{8}\z/',$r)||(int)str_replace('.','',$r)<=0)throw new RuntimeException('Cotação inválida.');}
 return $fx;
}
function gc_cash_load_fx(): ?array {
 $path=dirname(gc_config()['app']['storage_dir']).'/exchange-rates.json';
 if(!is_file($path))return null;
 try{$s=file_get_contents($path);if($s===false)return null;$fx=json_decode($s,true,16,JSON_THROW_ON_ERROR);if(!is_array($fx))return null;return gc_cash_valid_fx($fx,time());}catch(Throwable $e){return null;}
}
function gc_cash_convert(int $brlCents,string $currency,?array $fx): int {
 gc_cash_currency($currency);if($brlCents<0||$brlCents>100000000)throw new InvalidArgumentException('Valor fora do limite.');
 if($currency==='BRL')return $brlCents;
 if($fx===null)throw new RuntimeException('Não há cotação disponível para esta moeda.');
 $fx=gc_cash_valid_fx($fx,time());$rate=(int)str_replace('.','',$fx['rates'][$currency]);
 // Integer arithmetic and half-up rounding, always in the currency's minor unit.
 if($brlCents>intdiv(PHP_INT_MAX-50000000,$rate))throw new InvalidArgumentException('Valor fora do limite.');
 return intdiv($brlCents*$rate+50000000,100000000);
}
function gc_cash_money(int $minor,string $currency): string {
 $prefix=['BRL'=>'R$ ','EUR'=>'€ ','USD'=>'US$ '][gc_cash_currency($currency)];
 return $prefix.number_format($minor/100,2,',','.');
}
