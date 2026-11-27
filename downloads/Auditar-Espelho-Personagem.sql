/* ESPELHO DO PERSONAGEM: diagnostico somente leitura. Executar no SSMS. */
USE [gc];
SET NOCOUNT ON;

SELECT CharType, [Level], Promotion, [Exp]
FROM dbo.Characters
WHERE [Login] = N'ikki3'
ORDER BY CharType;

SELECT s.name AS Esquema, t.name AS Tabela, c.column_id AS Ordem,
       c.name AS Coluna, ty.name AS Tipo, c.max_length AS Tamanho
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id=t.schema_id
JOIN sys.columns c ON c.object_id=t.object_id
JOIN sys.types ty ON ty.user_type_id=c.user_type_id
WHERE t.name LIKE '%Equip%'
   OR t.name LIKE '%Wear%'
   OR t.name LIKE '%Character%'
   OR t.name IN ('GoodsObjectList','DurationItemObjectList','GoodsInfoList')
ORDER BY t.name,c.column_id;

SELECT s.name AS Esquema,p.name AS Procedure,
       OBJECT_DEFINITION(p.object_id) AS Definicao
FROM sys.procedures p
JOIN sys.schemas s ON s.schema_id=p.schema_id
WHERE p.name LIKE '%equip%'
   OR p.name LIKE '%wear%'
ORDER BY p.name;
