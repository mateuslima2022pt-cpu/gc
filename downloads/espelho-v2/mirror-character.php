<?php
declare(strict_types=1);
function gc_mirror_char_type(mixed $raw): int {
    if((!is_string($raw)&&!is_int($raw))||!preg_match('/\A[0-5]\z/',(string)$raw))throw new InvalidArgumentException('Personagem não disponível neste espelho.');
    return (int)$raw;
}
function gc_mirror_owned_character(array $characters,int $type): ?array {
    foreach($characters as $row){if((int)$row['CharType']===$type)return $row;}
    return null;
}
