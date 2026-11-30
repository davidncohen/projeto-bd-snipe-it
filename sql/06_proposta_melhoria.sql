-- Etapa 6 - Proposta de remodelagem do núcleo de patrimônio (assets, models, status_labels, maintenances)
-- Aplicar SOMENTE na cópia snipeit_proposta (ver scripts/aplicar_proposta.sh): o Snipe-IT original
-- não funcionaria com as colunas removidas sem ajustes no código da aplicação.
USE snipeit_proposta;

-- 0) Pré-condição: nenhum órfão (FKs só podem ser criadas sobre dados consistentes)
SELECT 'assets sem modelo' AS verificacao, COUNT(*) AS qtd
  FROM assets a LEFT JOIN models m ON m.id = a.model_id WHERE a.model_id IS NOT NULL AND m.id IS NULL
UNION ALL
SELECT 'assets sem status', COUNT(*)
  FROM assets a LEFT JOIN status_labels s ON s.id = a.status_id WHERE a.status_id IS NOT NULL AND s.id IS NULL
UNION ALL
SELECT 'models sem categoria', COUNT(*)
  FROM models m LEFT JOIN categories c ON c.id = m.category_id WHERE m.category_id IS NOT NULL AND c.id IS NULL;

-- 1) Tipos compatíveis com as PKs (INT -> INT UNSIGNED) e NOT NULL onde o negócio exige
ALTER TABLE models
    MODIFY manufacturer_id INT UNSIGNED NULL,
    MODIFY category_id     INT UNSIGNED NOT NULL;

ALTER TABLE assets
    MODIFY model_id        INT UNSIGNED NOT NULL,
    MODIFY status_id       INT UNSIGNED NOT NULL,
    MODIFY supplier_id     INT UNSIGNED NULL,
    MODIFY location_id     INT UNSIGNED NULL,
    MODIFY rtd_location_id INT UNSIGNED NULL,
    MODIFY asset_tag       VARCHAR(50)  NOT NULL;

-- 2) status_labels: três booleanos (deployable/pending/archived) viram um único ENUM
ALTER TABLE status_labels
    ADD COLUMN status_type ENUM('deployable','pending','undeployable','archived') NOT NULL DEFAULT 'undeployable' AFTER name;

UPDATE status_labels
   SET status_type = CASE WHEN archived = 1   THEN 'archived'
                          WHEN pending = 1    THEN 'pending'
                          WHEN deployable = 1 THEN 'deployable'
                          ELSE 'undeployable' END;

ALTER TABLE status_labels
    DROP COLUMN deployable,
    DROP COLUMN pending,
    DROP COLUMN archived,
    MODIFY name VARCHAR(100) NOT NULL,
    ADD CONSTRAINT uq_status_labels_name UNIQUE (name);

-- 3) Custódia: o par polimórfico (assigned_to, assigned_type) vira três colunas com FK real
ALTER TABLE assets
    ADD COLUMN assigned_user_id     INT UNSIGNED NULL,
    ADD COLUMN assigned_location_id INT UNSIGNED NULL,
    ADD COLUMN assigned_asset_id    INT UNSIGNED NULL;

UPDATE assets SET assigned_user_id     = assigned_to WHERE assigned_type = 'App\\Models\\User';
UPDATE assets SET assigned_location_id = assigned_to WHERE assigned_type = 'App\\Models\\Location';
UPDATE assets SET assigned_asset_id    = assigned_to WHERE assigned_type = 'App\\Models\\Asset';

-- 4) Contadores calculados e cópia de status saem da tabela (passam a ser derivados por visão)
ALTER TABLE assets
    DROP INDEX assets_assigned_type_assigned_to_index,
    DROP INDEX assets_deleted_at_assigned_type_assigned_to_index,
    DROP COLUMN assigned_to,
    DROP COLUMN assigned_type,
    DROP COLUMN checkout_counter,
    DROP COLUMN checkin_counter,
    DROP COLUMN archived;

-- 5) Unicidade de asset_tag entre ativos não excluídos (soft delete) com coluna gerada
ALTER TABLE assets
    ADD COLUMN ativo_flag TINYINT AS (IF(deleted_at IS NULL, 1, NULL)) VIRTUAL,
    ADD CONSTRAINT uq_assets_asset_tag_ativo UNIQUE (asset_tag, ativo_flag);

-- 6) CHECKs de domínio
ALTER TABLE assets
    ADD CONSTRAINT ck_assets_custo     CHECK (purchase_cost IS NULL OR purchase_cost >= 0),
    ADD CONSTRAINT ck_assets_garantia  CHECK (warranty_months IS NULL OR warranty_months BETWEEN 0 AND 120),
    ADD CONSTRAINT ck_assets_uma_custodia CHECK (
        (assigned_user_id IS NOT NULL) + (assigned_location_id IS NOT NULL) + (assigned_asset_id IS NOT NULL) <= 1);

-- 7) Chaves estrangeiras com regra ON DELETE explícita
ALTER TABLE models
    ADD CONSTRAINT fk_models_category     FOREIGN KEY (category_id)     REFERENCES categories (id)    ON DELETE RESTRICT,
    ADD CONSTRAINT fk_models_manufacturer FOREIGN KEY (manufacturer_id) REFERENCES manufacturers (id) ON DELETE SET NULL;

ALTER TABLE assets
    ADD CONSTRAINT fk_assets_model        FOREIGN KEY (model_id)             REFERENCES models (id)        ON DELETE RESTRICT,
    ADD CONSTRAINT fk_assets_status       FOREIGN KEY (status_id)            REFERENCES status_labels (id) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_assets_supplier     FOREIGN KEY (supplier_id)          REFERENCES suppliers (id)     ON DELETE SET NULL,
    ADD CONSTRAINT fk_assets_location     FOREIGN KEY (location_id)          REFERENCES locations (id)     ON DELETE SET NULL,
    ADD CONSTRAINT fk_assets_rtd_location FOREIGN KEY (rtd_location_id)      REFERENCES locations (id)     ON DELETE SET NULL,
    ADD CONSTRAINT fk_assets_user         FOREIGN KEY (assigned_user_id)     REFERENCES users (id)         ON DELETE RESTRICT,
    ADD CONSTRAINT fk_assets_loc_custodia FOREIGN KEY (assigned_location_id) REFERENCES locations (id)     ON DELETE RESTRICT,
    ADD CONSTRAINT fk_assets_pai          FOREIGN KEY (assigned_asset_id)    REFERENCES assets (id)        ON DELETE RESTRICT;

-- 8) maintenances: remove o texto duplicado do tipo e amarra a FK + CHECKs
ALTER TABLE maintenances
    DROP COLUMN asset_maintenance_type,
    MODIFY supplier_id INT UNSIGNED NULL,
    ADD CONSTRAINT fk_maint_type     FOREIGN KEY (maintenance_type_id) REFERENCES maintenance_types (id) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_maint_supplier FOREIGN KEY (supplier_id)         REFERENCES suppliers (id)         ON DELETE SET NULL,
    ADD CONSTRAINT ck_maint_custo    CHECK (cost IS NULL OR cost >= 0),
    ADD CONSTRAINT ck_maint_datas    CHECK (completed_at IS NULL OR completed_at >= start_date);

-- 9) Os contadores removidos passam a ser calculados a partir do histórico
CREATE OR REPLACE VIEW vw_contadores_ativo AS
SELECT a.id, a.asset_tag,
       SUM(l.action_type = 'checkout')     AS checkout_counter,
       SUM(l.action_type = 'checkin from') AS checkin_counter,
       MAX(CASE WHEN l.action_type = 'checkout' THEN l.created_at END) AS last_checkout
FROM assets a
LEFT JOIN action_logs l ON l.item_type = 'App\\Models\\Asset' AND l.item_id = a.id
GROUP BY a.id, a.asset_tag;

-- Resultado: restrições declaradas no núcleo
SELECT TABLE_NAME, CONSTRAINT_TYPE, COUNT(*) AS qtd
FROM information_schema.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'snipeit_proposta' AND TABLE_NAME IN ('assets','models','status_labels','maintenances')
GROUP BY TABLE_NAME, CONSTRAINT_TYPE
ORDER BY TABLE_NAME, CONSTRAINT_TYPE;
