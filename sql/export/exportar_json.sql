/* =====================================================================
   EXPORTAÇÃO MySQL -> JSON (para importar no MongoDB)
   Banco: buffet_eventos   |   Requer MySQL 8.0+
   Cada VIEW devolve 1 documento JSON por linha (coluna "doc"),
   formato NDJSON, aceito direto pelo mongoimport.
   ===================================================================== */
USE buffet_eventos;

/* ---------- clientes ---------- */
CREATE OR REPLACE VIEW v_export_clientes AS
SELECT JSON_OBJECT(
    '_id', c.id_cliente,
    'nome', c.nome,
    'telefone', c.telefone
) AS doc
FROM Cliente c;

/* ---------- cidades ---------- */
CREATE OR REPLACE VIEW v_export_cidades AS
SELECT JSON_OBJECT(
    '_id', c.id_cidade,
    'nome', c.nome,
    'taxa_deslocamento', c.taxa_deslocamento
) AS doc
FROM Cidade c;

/* ---------- produtos ---------- */
CREATE OR REPLACE VIEW v_export_produtos AS
SELECT JSON_OBJECT(
    '_id', p.id_produto,
    'nome', p.nome
) AS doc
FROM Produto p;

/* ---------- carrinhos ---------- */
CREATE OR REPLACE VIEW v_export_carrinhos AS
SELECT JSON_OBJECT(
    '_id', c.id_carrinho,
    'tipo_base', c.tipo_base,
    'capacidade', c.capacidade,
    'ativo', IF(c.ativo, CAST('true' AS JSON), CAST('false' AS JSON))
) AS doc
FROM Carrinho c;

/* ---------- terceirizados ---------- */
CREATE OR REPLACE VIEW v_export_terceirizados AS
SELECT JSON_OBJECT(
    '_id', t.id_terceirizado,
    'nome', t.nome,
    'telefone', t.telefone,
    'trabalho_hora', t.trabalho_hora
) AS doc
FROM Terceirizado t;

/* ---------- servicos (categoria, faixas de preço e produtos embutidos) ---------- */
CREATE OR REPLACE VIEW v_export_servicos AS
SELECT JSON_OBJECT(
    '_id', s.id_servico,
    'nome', s.nome,
    'descricao', s.descricao,
    'preco_base', s.preco_base,
    'categoria', JSON_OBJECT(
        'id_categoria', cat.id_categoria,
        'nome_categoria', cat.nome_categoria,
        'descricao', cat.descricao
    ),
    'faixas_preco', COALESCE((
        SELECT JSON_ARRAYAGG(JSON_OBJECT(
            'preco_por_pessoa', pc.preco_por_pessoa,
            'qtd_min_convidados', pc.qtd_min_Convidados,
            'qtd_max_convidados', pc.qtd_max_convidados))
        FROM Preco_convidado pc
        WHERE pc.fk_Servico_id_servico = s.id_servico
    ), JSON_ARRAY()),
    'produtos', COALESCE((
        SELECT JSON_ARRAYAGG(JSON_OBJECT(
            'id_produto', p.id_produto,
            'nome', p.nome,
            'quantidade_produto', sp.quantidade_produto,
            'custo_unitario', sp.custo_unitario))
        FROM SERVICO_PRODUTO sp
        JOIN Produto p ON p.id_produto = sp.FK_Produto_id_produto
        WHERE sp.FK_Servico_id_servico = s.id_servico
    ), JSON_ARRAY())
) AS doc
FROM Servico s
LEFT JOIN Categoria cat ON cat.id_categoria = s.fk_Categoria_id_categoria;

/* ---------- eventos (cidade, orçamento, serviços, terceirizados e carrinhos) ---------- */
CREATE OR REPLACE VIEW v_export_eventos AS
SELECT JSON_OBJECT(
    '_id', e.id_evento,
    'data_evento', JSON_OBJECT('$date', CONCAT(e.data_evento, 'T00:00:00Z')),
    'horario_inicio', TIME_FORMAT(e.horario_inicio, '%H:%i'),
    'horario_fim', TIME_FORMAT(e.horario_fim, '%H:%i'),
    'local', e.local,
    'status', e.status,
    'n_convidados', e.n_convidados,
    'id_cliente', e.fk_Cliente_id_cliente,
    'cidade', JSON_OBJECT(
        'id_cidade', ci.id_cidade,
        'nome', ci.nome,
        'taxa_deslocamento', ci.taxa_deslocamento
    ),
    'orcamento', (
        SELECT JSON_OBJECT(
            'valor_total', o.valor_total,
            'desconto', o.desconto,
            'valor_final', o.valor_final,
            'sinal_pagamento', o.sinal_pagamento)
        FROM Orcamento o
        WHERE o.fk_Evento_id_evento = e.id_evento
    ),
    'carrinhos', COALESCE((
        SELECT JSON_ARRAYAGG(ec.FK_Carrinho_id_carrinho)
        FROM EVENTO_CARRINHO ec
        WHERE ec.FK_Evento_id_evento = e.id_evento
    ), JSON_ARRAY()),
    'servicos', COALESCE((
        SELECT JSON_ARRAYAGG(JSON_OBJECT(
            'id_servico', s.id_servico,
            'nome', s.nome,
            'quantidade', es.quantidade,
            'preco_praticado', es.preco_praticado))
        FROM EVENTO_SERVICO es
        JOIN Servico s ON s.id_servico = es.FK_Servico_id_servico
        WHERE es.FK_Evento_id_evento = e.id_evento
    ), JSON_ARRAY()),
    'terceirizados', COALESCE((
        SELECT JSON_ARRAYAGG(JSON_OBJECT(
            'id_terceirizado', t.id_terceirizado,
            'nome', t.nome,
            'custo_mao_de_obra', et.Custo_mao_de_obra))
        FROM EVENTO_TERCEIRIZADO et
        JOIN Terceirizado t ON t.id_terceirizado = et.FK_Terceirizado_id_terceirizado
        WHERE et.FK_Evento_id_evento = e.id_evento
    ), JSON_ARRAY())
) AS doc
FROM Evento e
LEFT JOIN Cidade ci ON ci.id_cidade = e.fk_Cidade_id_cidade;
