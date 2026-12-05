# Exportação MySQL → JSON

Gera, a partir do banco relacional `buffet_eventos`, os documentos JSON que são importados no MongoDB.
O script `exportar_json.sql` cria uma **view por coleção** (`v_export_<coleção>`); cada view devolve **um documento JSON por linha** (formato NDJSON), aceito diretamente pelo `mongoimport`.

## Pré-requisitos
- MySQL **8.0 ou superior** (usa `JSON_OBJECT` e `JSON_ARRAYAGG`)
- Banco já criado e povoado: `sql/ddl/create.sql` e depois `sql/dml/insert.sql`
- MongoDB Database Tools (`mongoimport`) e `mongosh` para a importação e a conferência

## O que cada view gera

| View | Coleção | Tabelas de origem | Estrutura |
|---|---|---|---|
| `v_export_eventos` | `eventos` | Evento, Cidade, Orcamento, EVENTO_SERVICO, EVENTO_TERCEIRIZADO, EVENTO_CARRINHO | orçamento, cidade, serviços e terceirizados **embutidos**; carrinhos como array de ids; `id_cliente` como referência |
| `v_export_servicos` | `servicos` | Servico, Categoria, Preco_convidado, SERVICO_PRODUTO, Produto | categoria, faixas de preço e produtos **embutidos** |
| `v_export_clientes` | `clientes` | Cliente | documento simples |
| `v_export_cidades` | `cidades` | Cidade | documento simples |
| `v_export_produtos` | `produtos` | Produto | documento simples |
| `v_export_carrinhos` | `carrinhos` | Carrinho | documento simples |
| `v_export_terceirizados` | `terceirizados` | Terceirizado | documento simples |

Convenções: a chave primária vira `_id`; datas saem como `{"$date": "AAAA-MM-DDT00:00:00Z"}`; horários como texto `HH:MM`; `ativo` como `true`/`false`.

## Como usar (execute na raiz do repositório)

**1. Criar as views** (uma vez; repetir só se o esquema mudar)
```bash
mysql -u root -p < sql/export/exportar_json.sql
```

**2. Exportar para `mongodb/dados/`**
```bash
for c in clientes cidades produtos carrinhos terceirizados servicos eventos; do
  mysql -u root -p -N -B --raw --default-character-set=utf8mb4 \
    -e "SELECT doc FROM buffet_eventos.v_export_$c" > mongodb/dados/$c.json
done
```

**3. Importar no MongoDB**
```bash
for c in clientes cidades produtos carrinhos terceirizados servicos eventos; do
  mongoimport --db buffet_eventos --collection $c --file mongodb/dados/$c.json --drop
done
```

**4. Conferir as contagens**
```bash
mysql -u root -p < mongodb/conferencia/conferir_mysql.sql
mongosh buffet_eventos mongodb/conferencia/conferir_mongo.js
```
As duas saídas devem ser idênticas, inclusive `soma_valor_total` e `soma_sinal`.

### Windows
Use o **cmd** (ou Git Bash), não o PowerShell: o `>` do PowerShell 5 grava em UTF-16 e quebra os acentos. No cmd, o laço fica:
```bat
for %c in (clientes cidades produtos carrinhos terceirizados servicos eventos) do mysql -u root -p -N -B --raw --default-character-set=utf8mb4 -e "SELECT doc FROM buffet_eventos.v_export_%c" > mongodb\dados\%c.json
for %c in (clientes cidades produtos carrinhos terceirizados servicos eventos) do mongoimport --db buffet_eventos --collection %c --file mongodb\dados\%c.json --drop
```

## Resultado esperado (povoamento atual)

| Coleção | Documentos |
|---|---|
| clientes / cidades / carrinhos / terceirizados / servicos / eventos | 10 cada |
| produtos | 11 |

Itens embutidos: `eventos.servicos` 10 · `eventos.terceirizados` 9 · `eventos.carrinhos` 16 · `eventos.orcamento` 10 · `servicos.faixas_preco` 10 · `servicos.produtos` 22.
Somas de controle: `soma_valor_total` = 45500 · `soma_sinal` = 13100.

> Se o povoamento for alterado, estes números mudam: atualize esta tabela com a saída de `conferir_mysql.sql`.

## Observações
- O MySQL reordena as chaves dentro dos objetos JSON; isso não afeta o MongoDB.
- `--drop` apaga a coleção antes de importar, então a importação pode ser repetida sem duplicar documentos.
- Eventos sem serviços ou terceirizados saem com array vazio (`[]`), e não com `null`.
