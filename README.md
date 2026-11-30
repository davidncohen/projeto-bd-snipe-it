# Análise do Banco de Dados do Snipe-IT (MySQL 8)

Projeto prático da disciplina de Banco de Dados (prof.ª Andrezza de Melo Bonfim): análise do banco MySQL do
**Snipe-IT v8.8.4**, sistema open source de controle de patrimônio de TI.

**Equipe:** Aaron Christian, Danilo Gama, David Cohen, João Victor Barros e Jucicley Santos.

## Estrutura do repositório

| Caminho | Conteúdo | Etapa |
|---|---|---|
| `docker-compose.yml`, `.env.exemplo` | Ambiente com MySQL 8.0 + imagem oficial `snipe/snipe-it:v8.8.4` | 1 |
| `scripts/setup_docker.sh` | Sobe os containers, cria o admin, configura e carrega os dados | 1 e 4 |
| `scripts/setup_nativo_ubuntu.sh` | Alternativa sem Docker (Ubuntu 24.04, MySQL 8.0.46, PHP 8.3) | 1 |
| `docs/diagrama_er.png` / `.svg` / `.dot` | Diagrama ER das 15 tabelas do escopo | 2 |
| `docs/gerar_er.py` | Gera o diagrama a partir do `information_schema` (Graphviz) | 2 |
| `docs/diagrama_er_apresentacao.svg` | Diagrama do núcleo usado nos slides | 2 |
| `docs/Relatorio_SnipeIT.pdf` | Relatório final (fonte em `docs/relatorio_fonte.html`) | todas |
| `docs/ddl_original_15_tabelas.sql` | `SHOW CREATE TABLE` real das 15 tabelas | 2 |
| `sql/01_inspecao_esquema.sql` | Consultas ao `information_schema` (FKs, tipos, UNIQUE, charset) | 2 e 3 |
| `sql/02_evidencias_analise.sql` | Testes que provam cada ponto da análise crítica (terminam em `ROLLBACK`) | 3 |
| `carga/gerar_dados.py` | Carga reproduzível com Python + Faker (`seed=2026`) | 4 |
| `sql/03_consultas.sql` | As 5 consultas de negócio | 5 |
| `sql/04_visoes.sql` | As 2 visões e consultas sobre elas | 5 |
| `sql/05_conferencia.sql` | Conferência dos resultados por caminhos alternativos | 5 |
| `sql/06_proposta_melhoria.sql` | DDL da remodelagem (aplicado numa cópia: `snipeit_proposta`) | 6 |
| `sql/07_testes_proposta.sql`, `scripts/aplicar_proposta.sh` | Testes que mostram as novas restrições funcionando | 6 |
| `evidencias/` | Saída real de todos os scripts e prints da aplicação | todas |

## Requisitos

- Docker Desktop (Windows/macOS) ou Docker Engine com Compose (Linux) — caminho recomendado
- Python 3.10+ (para a carga de dados; o script cria um ambiente virtual `.venv` sozinho)
- `curl` (já vem no macOS e no Linux)
- Não precisa instalar o cliente `mysql`: os scripts usam o MySQL de dentro do container

## 1. Montar o ambiente (Docker)

```bash
git clone <url-deste-repositorio> snipeit-bd && cd snipeit-bd
cp .env.exemplo .env
./scripts/setup_docker.sh
```

O script:

1. sobe `db` (MySQL 8.0, porta `3307` no host) e `app` (Snipe-IT v8.8.4, porta `8000`);
2. espera o Snipe-IT responder em `http://localhost:8000/login` (o container roda `php artisan migrate` sozinho antes de abrir o servidor web);
3. cria o usuário **admin / Admin@12345** e a linha de `settings` (o que o assistente web de instalação faria);
4. cria o `.venv`, instala as dependências Python e executa a carga de dados.

Na primeira vez o Docker baixa as imagens (algumas centenas de MB). As imagens `mysql:8.0` e `snipe/snipe-it`
têm versão para Apple Silicon (arm64) e para Intel/AMD.

Acesse <http://localhost:8000> e faça login para confirmar que o sistema funciona.

> Observação: a imagem oficial do Snipe-IT usa MariaDB no `docker-compose.yml` dela. Trocamos para `mysql:8.0`,
> que é o SGBD exigido no projeto. O Snipe-IT suporta MySQL 8.0+.

### No Windows

Os scripts são em bash, então use o **Git Bash** (vem junto com o Git para Windows: <https://git-scm.com/download/win>).

Testado em 30/11/2026 num Windows 11 do grupo (Docker Desktop 4.101 com WSL 2, Python 3.15): mesmos números da
execução no Ubuntu. Prints e conferência em `evidencias/06` a `09`.

1. Instale o **Docker Desktop** escolhendo **All-users installation** e **WSL 2**. Se ele avisar que falta o WSL,
   rode `wsl --install` num PowerShell como administrador e reinicie o computador.
   Abra o Docker Desktop e espere aparecer "Engine running".
2. Instale o **Python 3** (<https://www.python.org/downloads/>, marque "Add python.exe to PATH").
3. Abra o **Git Bash** na pasta do repositório (botão direito na pasta → "Open Git Bash here") e rode:

```bash
./scripts/setup_docker.sh
./scripts/rodar_sql.sh
./scripts/aplicar_proposta.sh
```

O script acha o Python sozinho (`py`, `python3` ou `python`) e aceita um `.env` editado no Bloco de Notas.
O `.gitattributes` mantém os `.sh` com quebra de linha Unix mesmo clonando no Windows.

### Alternativa sem Docker (testada)

```bash
./scripts/setup_nativo_ubuntu.sh
cd snipe-it && php artisan serve --host=0.0.0.0 --port=8000
```

Foi assim que o ambiente de medição deste relatório foi montado: Ubuntu 24.04, **MySQL 8.0.46**, PHP 8.3.6, Snipe-IT
v8.8.4 (tag do GitHub `grokability/snipe-it`), 64 tabelas criadas pelas *migrations*.

## 2. Carga de dados (Etapa 4)

```bash
pip install -r carga/requirements.txt
python3 carga/gerar_dados.py --host 127.0.0.1 --port 3307 --user snipeit --password snipeit --db snipeit
```

(No caminho nativo, use `--port 3306` ou omita os parâmetros.) O script **apaga e recria** os dados das tabelas do
escopo (mantém o admin) e gera, sempre iguais por causa da *seed*:

| Tabela | Linhas | Tabela | Linhas |
|---|---:|---|---:|
| users | 601 | assets | 4.000 |
| companies | 4 | models | 55 |
| locations | 17 | categories | 16 |
| departments | 12 | manufacturers | 15 |
| suppliers | 18 | status_labels | 6 |
| maintenances | 720 | licenses | 30 |
| accessories | 25 | consumables | 25 |
| action_logs | 26.472 | | |

Todos os dados são fictícios (Faker `pt_BR`, e-mails `@example.com`). O histórico em `action_logs` é coerente com a
situação de cada ativo (quem está com o equipamento, contadores de saída/devolução, auditorias).

## 3. Rodar as consultas, visões e testes

```bash
./scripts/rodar_sql.sh
./scripts/aplicar_proposta.sh
```

O primeiro gera em `evidencias/` a saída de `sql/01` a `sql/05`. O segundo copia o banco para `snipeit_proposta`, aplica `sql/06` e roda `sql/07` com `--force`: os 6 comandos inválidos
devem falhar (erros 1452, 1062, 3819, 3819, 1451, 3819) e os 2 testes positivos devem passar.

No caminho nativo (sem Docker), informe o cliente local:
`MYSQL="mysql --default-character-set=utf8mb4 -h127.0.0.1 -usnipeit -psnipeit" ./scripts/rodar_sql.sh` e
`MYSQL_ROOT="sudo mysql --default-character-set=utf8mb4" DUMP_ROOT="sudo mysqldump" ./scripts/aplicar_proposta.sh`.

> A consulta C4 usa `CURDATE()` (garantias que vencem nos próximos 90 dias); os números do relatório são de 30/11/2026.

Para desligar: `docker compose down` (mantém os dados) ou `docker compose down -v` (apaga tudo).

## 4. Diagrama ER

```bash
pip install pymysql   # e o Graphviz: brew install graphviz (macOS) ou sudo apt-get install graphviz
python3 docs/gerar_er.py docs/diagrama_er
```

Como o banco não declara chaves estrangeiras, os relacionamentos do diagrama foram identificados pelas colunas
`*_id` e confirmados no código da aplicação (`app/Models/*.php`). Linhas tracejadas = FK lógica (não declarada);
linhas vermelhas = relacionamento polimórfico (`*_type` + `*_id`).

## Fontes

- Snipe-IT — documentação oficial: <https://snipe-it.readme.io/docs> (instalação e Docker)
- Snipe-IT — código-fonte v8.8.4: <https://github.com/grokability/snipe-it/tree/v8.8.4>
- MySQL 8.0 Reference Manual — `CHECK` constraints, `FOREIGN KEY`, colunas geradas, `utf8mb4`
- Faker (Python): <https://faker.readthedocs.io>
