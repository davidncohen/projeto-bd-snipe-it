-- Etapa 3 - Testes que comprovam os pontos da análise crítica.
-- Tudo roda dentro de uma transação e termina em ROLLBACK: o banco não é alterado.
USE snipeit;
START TRANSACTION;

-- Ponto 1: sem FK, o banco aceita um ativo apontando para modelo, status e usuário inexistentes
INSERT INTO assets (asset_tag, model_id, status_id, assigned_to, assigned_type, created_at)
VALUES ('PAT-ORFAO', 999999, 999999, 999999, 'App\\Models\\User', NOW());

SELECT a.asset_tag, a.model_id, m.id AS modelo_encontrado, a.status_id, s.id AS status_encontrado
FROM assets a
LEFT JOIN models m ON m.id = a.model_id
LEFT JOIN status_labels s ON s.id = a.status_id
WHERE a.asset_tag = 'PAT-ORFAO';

-- Ponto 1 (ON DELETE): apagar de verdade um modelo em uso deixa os ativos órfãos, sem erro
SELECT model_id, COUNT(*) AS ativos_do_modelo FROM assets WHERE model_id = 1;
DELETE FROM models WHERE id = 1;
SELECT COUNT(*) AS ativos_orfaos
FROM assets a LEFT JOIN models m ON m.id = a.model_id
WHERE a.model_id IS NOT NULL AND m.id IS NULL;

-- Ponto 2: asset_tag e username sem UNIQUE: duplicatas são aceitas pelo banco
INSERT INTO assets (asset_tag, model_id, status_id, created_at) VALUES ('PAT-000001', 2, 2, NOW());
SELECT asset_tag, COUNT(*) AS vezes FROM assets WHERE asset_tag = 'PAT-000001' GROUP BY asset_tag;

INSERT INTO users (username, email, password, first_name, created_at)
SELECT username, email, password, 'Duplicado', NOW() FROM users WHERE id = 2;
SELECT username, COUNT(*) AS vezes FROM users WHERE username = (SELECT username FROM users WHERE id = 2) GROUP BY username;

-- Ponto 2: sem CHECK, valores sem sentido são aceitos
UPDATE assets SET purchase_cost = -5000, warranty_months = -12 WHERE id = 2;
UPDATE status_labels SET deployable = 1, pending = 1, archived = 1 WHERE id = 1;
SELECT id, purchase_cost, warranty_months FROM assets WHERE id = 2;
SELECT id, name, deployable, pending, archived FROM status_labels WHERE id = 1;

-- Ponto 3: contador calculado (checkout_counter) não acompanha o histórico
SET @ativo = (SELECT id FROM assets ORDER BY checkout_counter DESC, id LIMIT 1);
SELECT id, asset_tag, checkout_counter,
       (SELECT COUNT(*) FROM action_logs l
        WHERE l.item_type = 'App\\Models\\Asset' AND l.item_id = assets.id AND l.action_type = 'checkout') AS checkouts_no_log
FROM assets WHERE id = @ativo;
DELETE FROM action_logs WHERE item_type = 'App\\Models\\Asset' AND item_id = @ativo AND action_type = 'checkout';
SELECT id, asset_tag, checkout_counter,
       (SELECT COUNT(*) FROM action_logs l
        WHERE l.item_type = 'App\\Models\\Asset' AND l.item_id = assets.id AND l.action_type = 'checkout') AS checkouts_no_log
FROM assets WHERE id = @ativo;

-- Ponto 3: o tipo de manutenção está gravado duas vezes (texto + FK) e pode divergir
UPDATE maintenances SET asset_maintenance_type = 'Calibration', maintenance_type_id = 2 WHERE id = 1;
SELECT m.id, m.asset_maintenance_type AS tipo_texto, t.name AS tipo_pela_fk
FROM maintenances m JOIN maintenance_types t ON t.id = m.maintenance_type_id
WHERE m.id = 1;

-- Ponto 3: users.legacy_company_id é cópia da tabela pivô company_user e pode divergir
UPDATE users SET legacy_company_id = 4 WHERE id = 5;
SELECT u.id, u.legacy_company_id AS empresa_na_copia, cu.company_id AS empresa_no_pivo
FROM users u JOIN company_user cu ON cu.user_id = u.id WHERE u.id = 5;

-- Charset: utf8mb4 guarda emoji (4 bytes); LENGTH conta bytes, CHAR_LENGTH conta caracteres
SELECT name, CHAR_LENGTH(name) AS caracteres, LENGTH(name) AS bytes, HEX(RIGHT(name, 1)) AS emoji_hex
FROM assets WHERE name LIKE '%📱%' LIMIT 1;

ROLLBACK;
