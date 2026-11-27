<?php
declare(strict_types=1);
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
ini_set('display_errors','1');
echo "INICIO DO TESTE SQL\n";
try {
    require __DIR__.'/GlobalChase/includes/db.php';
    $pdo=db();
    echo "CONEXAO SQL OK\n";
    echo "Banco: ",$pdo->query('SELECT DB_NAME()')->fetchColumn(),"\n";
    $stmt=$pdo->query("SELECT HAS_PERMS_BY_NAME(DB_NAME(),'DATABASE','CREATE TABLE')");
    echo "Permissao CREATE TABLE: ",(int)$stmt->fetchColumn(),"\n";
} catch (Throwable $e) {
    echo "FALHA: ",get_class($e),"\n";
    echo "Codigo: ",$e->getCode(),"\n";
    if($e instanceof PDOException) {
        echo "SQLSTATE: ",$e->errorInfo[0]??'',"\n";
        echo "Codigo SQL: ",$e->errorInfo[1]??'',"\n";
        $code=(int)($e->errorInfo[1]??0);
        if($code===18456) echo "Login SQL recusado: confira usuario, senha e autenticacao SQL.\n";
        elseif($code===4060) echo "O login nao conseguiu abrir o banco configurado.\n";
        elseif(in_array($code,[53,10061,258,10060],true)) echo "Servidor ou porta SQL inacessivel.\n";
        else echo "A conexao falhou; os codigos acima identificam a causa sem expor a senha.\n";
    } else {
        echo "Confira a extensao PDO_SQLSRV e o arquivo privado de configuracao.\n";
    }
}
echo "FIM DO TESTE\n";
