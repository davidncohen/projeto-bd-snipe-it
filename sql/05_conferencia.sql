-- Etapa 5 - Conferência dos resultados por um caminho diferente (amostras pequenas)
USE snipeit;

-- C1: o grupo "Servidor / HP" contado por outro caminho (subconsultas IN, sem JOIN)
SELECT COUNT(*) AS qtd_ativos, SUM(purchase_cost) AS valor_total
FROM assets
WHERE deleted_at IS NULL
  AND status_id IN (SELECT id FROM status_labels WHERE archived = 0)
  AND model_id IN (SELECT id FROM models
                   WHERE category_id = (SELECT id FROM categories WHERE name = 'Servidor')
                     AND manufacturer_id = (SELECT id FROM manufacturers WHERE name = 'HP'));

-- C2: os 2 colaboradores sem equipamento do Atendimento, conferidos com NOT EXISTS
SELECT u.id, u.username, u.first_name, u.last_name
FROM users u
WHERE u.deleted_at IS NULL
  AND u.department_id = (SELECT id FROM departments WHERE name = 'Atendimento')
  AND NOT EXISTS (SELECT 1 FROM assets a
                  WHERE a.assigned_to = u.id AND a.assigned_type = 'App\\Models\\User' AND a.deleted_at IS NULL);

-- C3: manutenções do primeiro colocado, linha a linha, para somar à mão
SELECT mt.id, mt.name, mt.start_date, mt.cost, a.purchase_cost
FROM maintenances mt
JOIN assets a ON a.id = mt.item_id
WHERE a.asset_tag = (SELECT asset_tag FROM assets WHERE asset_tag = 'PAT-003272');

-- C4: data de compra + meses de garantia do primeiro da lista
SELECT asset_tag, purchase_date, warranty_months,
       DATE_ADD(purchase_date, INTERVAL warranty_months MONTH) AS fim_garantia
FROM assets WHERE asset_tag = 'PAT-000160';

-- C5: a média usada no HAVING, calculada separadamente
SELECT COUNT(*) AS ativos_em_uso, COUNT(DISTINCT model_id) AS modelos_com_uso,
       ROUND(COUNT(*) / COUNT(DISTINCT model_id), 2) AS media_por_modelo
FROM assets
WHERE deleted_at IS NULL AND assigned_to IS NOT NULL;

-- V1 x V2: equipamentos com colaborador na V1 devem somar o total da V2
SELECT (SELECT COUNT(*) FROM vw_ativos_detalhados WHERE tipo_custodia = 'Com colaborador') AS total_v1,
       (SELECT SUM(equipamentos_em_uso) FROM vw_patrimonio_por_departamento)              AS total_v2;
