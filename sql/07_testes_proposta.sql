-- Etapa 6 - Os mesmos ataques da análise crítica, agora contra o banco remodelado.
-- Rodar com: mysql --force ... < sql/07_testes_proposta.sql  (cada comando deve FALHAR com erro)
USE snipeit_proposta;

-- Modelo inexistente -> erro 1452 (FK)
INSERT INTO assets (asset_tag, model_id, status_id) VALUES ('PAT-ORFAO', 999999, 2);

-- Patrimônio duplicado entre ativos não excluídos -> erro 1062 (UNIQUE)
INSERT INTO assets (asset_tag, model_id, status_id) VALUES ('PAT-000002', 2, 2);

-- Custo negativo -> erro 3819 (CHECK)
UPDATE assets SET purchase_cost = -5000 WHERE id = 2;

-- Ativo com duas custódias ao mesmo tempo -> erro 3819 (CHECK)
UPDATE assets SET assigned_user_id = 2, assigned_location_id = 5 WHERE id = 2;

-- Excluir modelo em uso -> erro 1451 (ON DELETE RESTRICT)
DELETE FROM models WHERE id = 2;

-- Manutenção concluída antes de começar -> erro 3819 (CHECK)
UPDATE maintenances SET completed_at = DATE_SUB(start_date, INTERVAL 1 DAY) WHERE id = 1;

-- Agora o que DEVE funcionar: reaproveitar um asset_tag de um ativo excluído (soft delete)
SET @tag_excluida = (SELECT asset_tag FROM assets WHERE deleted_at IS NOT NULL LIMIT 1);
START TRANSACTION;
INSERT INTO assets (asset_tag, model_id, status_id) VALUES (@tag_excluida, 2, 2);
SELECT asset_tag, deleted_at IS NOT NULL AS excluido FROM assets WHERE asset_tag = @tag_excluida;
ROLLBACK;

-- E os contadores derivados batem com os que existiam na tabela original
SELECT p.id, p.asset_tag, p.checkout_counter AS contador_derivado, o.checkout_counter AS contador_original
FROM vw_contadores_ativo p
JOIN snipeit.assets o ON o.id = p.id
ORDER BY o.checkout_counter DESC
LIMIT 3;
