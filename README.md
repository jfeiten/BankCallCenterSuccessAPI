# Bank Call Center Success API

API REST do projeto **[BankCalls](https://github.com/jfeiten/BankCalls)**.

O front-end em [jfeiten/BankCalls](https://github.com/jfeiten/BankCalls) consome esta API para listar clientes, cadastrar leads, obter o *score* de propensão à contratação e exibir explicações individuais (valores SHAP).

O contexto de negócio está no repositório da aplicação: um modelo de *machine learning* prioriza a fila de telemarketing bancário, reduzindo ligações improdutivas e aumentando a taxa de conversão. A aplicação em produção está em [bankcalls-production.up.railway.app](https://bankcalls-production.up.railway.app/).

## O que esta API faz

- Expõe cadastro, listagem e detalhes de clientes em SQLite.
- Chama o modelo treinado em **R** (Random Forest / tidymodels) para prever a probabilidade de o cliente aceitar a campanha.
- Calcula e armazena valores **SHAP**, usados pelo front-end para explicar cada predição.
- Protege os endpoints com autenticação HTTP Basic (`API_USERNAME` e `API_PASSWORD`).

## Stack

| Camada | Tecnologia |
| --- | --- |
| API | Python 3, FastAPI, Uvicorn |
| Persistência | SQLite (`Python/db.sqlite3`, gerado localmente) |
| Modelo e SHAP | R 4.4, renv, tidymodels, ranger, fastshap |
| Empacotamento | Docker (`rocker/r-ver:4.4.3`) |

## Estrutura

```
Python/          FastAPI, scripts de banco e requirements
  src/api.py     Endpoints REST
  src/create_db.py
  src/import_data_to_db.py
R/               Projeto R (treino, predição e SHAP)
  src/           Scripts
  renv.lock      Dependências R
  data/          Base UCI Bank Marketing
Dockerfile       Imagem com R + Python
```

Artefatos grandes do R (`R/cache/`, `R/sessions/*.RData`) **não entram no Git** (somam ~2 GB e ultrapassam o limite de 100 MB do GitHub). São necessários para predição e para o build Docker. Gere-os localmente a partir dos scripts em `R/src/` ou copie-os de um ambiente que já tenha o modelo treinado.

## Endpoints

Todos exigem HTTP Basic Auth.

| Método | Rota | Descrição |
| --- | --- | --- |
| `GET` | `/list_customers/` | Lista clientes (id, nome, telefone, status, *score*) |
| `GET` | `/customers/{id}` | Detalhe completo do cliente |
| `POST` | `/customers/` | Cadastra um novo cliente |
| `GET` | `/predict_score/?customer_id=` | Roda o modelo R e devolve *score* e rótulo |
| `POST` | `/update_customer_prediction/{id}` | Prediz e grava o resultado no banco |
| `GET` | `/predictions/{id}` | Lê a predição já persistida |
| `GET` | `/calculate_shap/` | Calcula SHAP (via R) para quem ainda não tem |
| `POST` | `/update_shap_values/` | Calcula SHAP e grava em `shap_values` |
| `GET` | `/customers/{id}/shap_values/` | Valores SHAP de um cliente |

A documentação interativa fica em `/docs` quando o servidor está no ar.

## Como rodar localmente

### 1. Variáveis de ambiente

```bash
cp Python/.env.example Python/.env
```

Edite `Python/.env` com usuário e senha da API.

### 2. Banco SQLite

```bash
cd Python
python src/create_db.py
python src/import_data_to_db.py   # opcional: amostra em Python/data/sample_data.csv
```

### 3. Ambiente Python

```bash
cd Python
python -m venv env
source env/bin/activate
pip install -r requirements.txt
uvicorn src.api:app --host 0.0.0.0 --port 8000
```

### 4. Ambiente R (predição e SHAP)

No diretório `R/`:

```r
renv::restore()
```

É preciso ter o modelo em `R/cache/model_prd.rds` (e, para o Docker, também `R/sessions/analysis.RData`). Sem esses arquivos, os endpoints de predição e SHAP falham.

A API assume que o projeto R está em `../R` em relação a `Python/`.

## Docker

O `Dockerfile` instala R 4.4, restaura o `renv.lock`, cria o venv Python e sobe o Uvicorn na porta **8080**.

```bash
docker build -t bank-call-center-api .
docker run -p 8080:8080 --env-file Python/.env bank-call-center-api
```

O build copia `R/cache` e `R/sessions/analysis.RData`. Esses caminhos precisam existir na máquina que gera a imagem.

## Relação com o front-end

Este repositório é só o *backend*. A interface do call center, a fila de priorização e a visualização dos SHAP estão em:

**https://github.com/jfeiten/BankCalls**
