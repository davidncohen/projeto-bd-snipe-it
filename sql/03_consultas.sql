-- Etapa 5 - Cinco consultas de negócio sobre os dados gerados na Etapa 4
USE snipeit;

-- C1 (INNER JOIN + GROUP BY com COUNT, SUM e AVG)
-- Pergunta: qual é o valor do patrimônio em circulação por categoria e fabricante?
SELECT c.name                        AS categoria,
       mf.name                       AS fabricante,
       COUNT(*)                      AS qtd_ativos,
       SUM(a.purchase_cost)          AS valor_total,
       ROUND(AVG(a.purchase_cost), 2) AS custo_medio
FROM assets a
INNER JOIN models m         ON m.id  = a.model_id
INNER JOIN categories c     ON c.id  = m.category_id
INNER JOIN manufacturers mf ON mf.id = m.manufacturer_id
INNER JOIN status_labels s  ON s.id  = a.status_id
WHERE a.deleted_at IS NULL
  AND s.archived = 0
GROUP BY c.name, mf.name
ORDER BY valor_total DESC
LIMIT 10;

-- C2 (LEFT JOIN + GROUP BY)
-- Pergunta: em cada departamento, quantos colaboradores ativos estão sem nenhum equipamento?
SELECT d.name                                 AS departamento,
       COUNT(DISTINCT u.id)                   AS colaboradores,
       COUNT(DISTINCT CASE WHEN a.id IS NULL THEN u.id END) AS sem_equipamento
FROM users u
LEFT JOIN departments d ON d.id = u.department_id
LEFT JOIN assets a
       ON a.assigned_to = u.id
      AND a.assigned_type = 'App\\Models\\User'
      AND a.deleted_at IS NULL
WHERE u.deleted_at IS NULL
  AND u.id > 1
GROUP BY d.name
ORDER BY sem_equipamento DESC;

-- C3 (subconsulta no FROM + INNER JOIN)
-- Pergunta: quais ativos já gastaram em manutenção mais de 30% do valor de compra (candidatos a substituição)?
SELECT a.asset_tag,
       m.name                                         AS modelo,
       a.purchase_cost                                AS valor_compra,
       gm.total_manutencao,
       gm.qtd_manutencoes,
       ROUND(100 * gm.total_manutencao / a.purchase_cost, 1) AS pct_do_valor
FROM assets a
INNER JOIN models m ON m.id = a.model_id
INNER JOIN (
        SELECT item_id, SUM(cost) AS total_manutencao, COUNT(*) AS qtd_manutencoes
        FROM maintenances
        WHERE item_type = 'App\\Models\\Asset' AND deleted_at IS NULL
        GROUP BY item_id
     ) gm ON gm.item_id = a.id
WHERE a.deleted_at IS NULL
  AND gm.total_manutencao > 0.30 * a.purchase_cost
ORDER BY pct_do_valor DESC;

-- C4 (WHERE + ORDER BY + LIMIT)
-- Pergunta: quais são os 10 equipamentos em uso cuja garantia vence primeiro nos próximos 90 dias, e com quem estão?
SELECT a.asset_tag,
       m.name                                                   AS modelo,
       CONCAT(u.first_name, ' ', u.last_name)                   AS responsavel,
       DATE_ADD(a.purchase_date, INTERVAL a.warranty_months MONTH) AS fim_garantia,
       DATEDIFF(DATE_ADD(a.purchase_date, INTERVAL a.warranty_months MONTH), CURDATE()) AS dias_restantes
FROM assets a
INNER JOIN models m ON m.id = a.model_id
INNER JOIN users u  ON u.id = a.assigned_to AND a.assigned_type = 'App\\Models\\User'
WHERE a.deleted_at IS NULL
  AND DATE_ADD(a.purchase_date, INTERVAL a.warranty_months MONTH)
      BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 90 DAY)
ORDER BY fim_garantia ASC, a.asset_tag
LIMIT 10;

-- C5 (subconsulta escalar no WHERE + GROUP BY)
-- Pergunta: quais modelos têm mais unidades em uso do que a média de unidades em uso por modelo?
SELECT m.name    AS modelo,
       c.name    AS categoria,
       COUNT(*)  AS em_uso
FROM assets a
INNER JOIN models m     ON m.id = a.model_id
INNER JOIN categories c ON c.id = m.category_id
WHERE a.deleted_at IS NULL
  AND a.assigned_to IS NOT NULL
GROUP BY m.id, m.name, c.name
HAVING COUNT(*) > (
        SELECT AVG(qtd) FROM (
            SELECT COUNT(*) AS qtd
            FROM assets
            WHERE deleted_at IS NULL AND assigned_to IS NOT NULL
            GROUP BY model_id
        ) por_modelo
     )
ORDER BY em_uso DESC, modelo;
