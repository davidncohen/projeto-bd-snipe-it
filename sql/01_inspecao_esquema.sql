-- Etapa 2/3 - Inspeção do esquema real do Snipe-IT (v8.8.4) via information_schema
USE snipeit;

-- 1) Quantas tabelas existem e quantas restrições de cada tipo foram declaradas
SELECT COUNT(*) AS total_tabelas
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'snipeit';

SELECT CONSTRAINT_TYPE, COUNT(*) AS quantidade
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'snipeit'
GROUP BY CONSTRAINT_TYPE;

-- 2) Chaves estrangeiras declaradas (em todo o banco) e suas regras ON DELETE
SELECT rc.TABLE_NAME, k.COLUMN_NAME, k.REFERENCED_TABLE_NAME, rc.DELETE_RULE
FROM information_schema.REFERENTIAL_CONSTRAINTS rc
JOIN information_schema.KEY_COLUMN_USAGE k
  ON k.CONSTRAINT_NAME = rc.CONSTRAINT_NAME AND k.TABLE_SCHEMA = rc.CONSTRAINT_SCHEMA
WHERE rc.CONSTRAINT_SCHEMA = 'snipeit';

-- 3) Colunas *_id das 15 tabelas do escopo (todas candidatas a FK, nenhuma declarada)
SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE, IS_NULLABLE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'snipeit'
  AND TABLE_NAME IN ('assets','models','categories','manufacturers','status_labels','users','locations',
                     'companies','departments','suppliers','action_logs','maintenances','licenses',
                     'accessories','consumables')
  AND (COLUMN_NAME LIKE '%\_id' OR COLUMN_NAME IN ('assigned_to','created_by','manager_id','completed_by'))
ORDER BY TABLE_NAME, COLUMN_NAME;

-- 4) Incompatibilidade de tipos: coluna "FK" INT (com sinal) apontando para PK INT UNSIGNED
SELECT c.TABLE_NAME, c.COLUMN_NAME, c.COLUMN_TYPE AS tipo_fk, p.TABLE_NAME AS tabela_pai, p.COLUMN_TYPE AS tipo_pk
FROM information_schema.COLUMNS c
JOIN information_schema.COLUMNS p
  ON p.TABLE_SCHEMA = c.TABLE_SCHEMA AND p.COLUMN_NAME = 'id'
 AND p.TABLE_NAME = CASE c.COLUMN_NAME
        WHEN 'model_id' THEN 'models'
        WHEN 'status_id' THEN 'status_labels'
        WHEN 'supplier_id' THEN 'suppliers'
        WHEN 'location_id' THEN 'locations'
        WHEN 'rtd_location_id' THEN 'locations'
        WHEN 'category_id' THEN 'categories'
        WHEN 'manufacturer_id' THEN 'manufacturers'
        WHEN 'department_id' THEN 'departments'
        WHEN 'company_id' THEN 'companies'
        WHEN 'manager_id' THEN 'users'
        WHEN 'created_by' THEN 'users'
     END
WHERE c.TABLE_SCHEMA = 'snipeit'
  AND c.TABLE_NAME IN ('assets','models','users','departments','locations','licenses','accessories','consumables','action_logs')
  AND c.COLUMN_TYPE <> p.COLUMN_TYPE
ORDER BY c.TABLE_NAME, c.COLUMN_NAME;

-- 5) Índices UNIQUE existentes (asset_tag, username e email não aparecem)
SELECT TABLE_NAME, INDEX_NAME, GROUP_CONCAT(COLUMN_NAME ORDER BY SEQ_IN_INDEX) AS colunas
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'snipeit' AND NON_UNIQUE = 0 AND INDEX_NAME <> 'PRIMARY'
GROUP BY TABLE_NAME, INDEX_NAME;

-- 6) Charset/collation das tabelas e do servidor
SELECT TABLE_COLLATION, COUNT(*) AS tabelas
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'snipeit'
GROUP BY TABLE_COLLATION;

SELECT @@character_set_server AS charset_servidor, @@collation_server AS collation_servidor;

-- 7) Quantas colunas VARCHAR(191) existem nas 15 tabelas (herança do limite de índice do MySQL 5.6)
SELECT COUNT(*) AS colunas_varchar_191
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'snipeit' AND COLUMN_TYPE = 'varchar(191)'
  AND TABLE_NAME IN ('assets','models','categories','manufacturers','status_labels','users','locations',
                     'companies','departments','suppliers','action_logs','maintenances','licenses',
                     'accessories','consumables');
