-- Etapa 5 - Duas visões que encapsulam as consultas mais usadas
USE snipeit;

-- V1: ficha completa de cada ativo (substitui 9 junções repetidas em todo relatório)
CREATE OR REPLACE VIEW vw_ativos_detalhados AS
SELECT a.id,
       a.asset_tag                                       AS patrimonio,
       a.serial,
       m.name                                            AS modelo,
       c.name                                            AS categoria,
       mf.name                                           AS fabricante,
       s.name                                            AS situacao,
       CASE WHEN a.assigned_to IS NULL THEN 'Disponível'
            WHEN a.assigned_type = 'App\\Models\\User' THEN 'Com colaborador'
            WHEN a.assigned_type = 'App\\Models\\Location' THEN 'Em local'
            ELSE 'Em outro ativo' END                    AS tipo_custodia,
       CONCAT(u.first_name, ' ', u.last_name)            AS responsavel,
       d.name                                            AS departamento,
       l.name                                            AS local_atual,
       sp.name                                           AS fornecedor,
       co.name                                           AS empresa,
       a.purchase_date                                   AS data_compra,
       a.purchase_cost                                   AS valor_compra,
       DATE_ADD(a.purchase_date, INTERVAL a.warranty_months MONTH) AS fim_garantia,
       a.next_audit_date                                 AS proxima_auditoria
FROM assets a
INNER JOIN models m          ON m.id  = a.model_id
INNER JOIN categories c      ON c.id  = m.category_id
INNER JOIN manufacturers mf  ON mf.id = m.manufacturer_id
INNER JOIN status_labels s   ON s.id  = a.status_id
LEFT JOIN users u            ON u.id  = a.assigned_to AND a.assigned_type = 'App\\Models\\User'
LEFT JOIN departments d      ON d.id  = u.department_id
LEFT JOIN locations l        ON l.id  = a.location_id
LEFT JOIN suppliers sp       ON sp.id = a.supplier_id
LEFT JOIN companies co       ON co.id = a.company_id
WHERE a.deleted_at IS NULL;

-- V2: painel por departamento (colaboradores, equipamentos, valor e custo de manutenção)
CREATE OR REPLACE VIEW vw_patrimonio_por_departamento AS
SELECT d.id                                   AS departamento_id,
       d.name                                 AS departamento,
       (SELECT COUNT(*) FROM users u2
         WHERE u2.department_id = d.id AND u2.deleted_at IS NULL) AS colaboradores,
       COUNT(a.id)                            AS equipamentos_em_uso,
       COALESCE(SUM(a.purchase_cost), 0)      AS valor_em_uso,
       ROUND(COALESCE(SUM(a.purchase_cost), 0) /
             NULLIF((SELECT COUNT(*) FROM users u3
                      WHERE u3.department_id = d.id AND u3.deleted_at IS NULL), 0), 2) AS valor_por_colaborador,
       COALESCE(SUM(mt.custo), 0)             AS custo_manutencao
FROM departments d
LEFT JOIN users u  ON u.department_id = d.id AND u.deleted_at IS NULL
LEFT JOIN assets a ON a.assigned_to = u.id AND a.assigned_type = 'App\\Models\\User' AND a.deleted_at IS NULL
LEFT JOIN (SELECT item_id, SUM(cost) AS custo
             FROM maintenances
            WHERE item_type = 'App\\Models\\Asset' AND deleted_at IS NULL
            GROUP BY item_id) mt ON mt.item_id = a.id
GROUP BY d.id, d.name;

-- Uso das visões
SELECT patrimonio, modelo, situacao, responsavel, departamento, fim_garantia
FROM vw_ativos_detalhados
WHERE categoria = 'Notebook' AND tipo_custodia = 'Com colaborador'
ORDER BY fim_garantia
LIMIT 5;

SELECT tipo_custodia, COUNT(*) AS qtd, SUM(valor_compra) AS valor
FROM vw_ativos_detalhados
GROUP BY tipo_custodia;

SELECT departamento, colaboradores, equipamentos_em_uso, valor_em_uso, valor_por_colaborador, custo_manutencao
FROM vw_patrimonio_por_departamento
ORDER BY valor_em_uso DESC;
