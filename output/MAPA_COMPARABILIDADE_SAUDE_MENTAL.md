# Mapa de comparabilidade — Saúde Mental PeNSE 2012–2024

Documento de referência. Mostra quais perguntas de saúde mental dão pra encadear em série histórica e por quê (ou por que não).

## 1. Fontes disponíveis

| Fonte (arquivo no projeto) | Onda | Universo | Geografia | Janela temporal das perguntas |
|---|---|---|---|---|
| `dados_brutos/pense_2012_9ano/tab2.12.*.xls` | PeNSE 2012, Tema 2.12 | 9° ano EF | Grandes Regiões + 26 capitais + DF | "últimos 12 meses" |
| `dados_brutos/pense_2015_9ano/Amostra_1_Tema_19_Saude_Mental.xls` | PeNSE 2015, Amostra 1, Tema 19 | 9° ano EF | Regiões + 27 UFs + 27 capitais | "12 meses anteriores à pesquisa" |
| `dados_brutos/pense_2019_9ano/Tema_12_Saude_Mental.xls` | PeNSE 2019, Tema 12 | 9° ano EF | 27 capitais (Total das Capitais) | "30 dias anteriores à pesquisa" (exceto sem amigos) |
| `dados_brutos/pense_2009_2019_9ano/Tema_03_Saude_Mental.xls` | Consolidado longitudinal 9° ano | 9° ano EF | Total Capitais + 26 capitais + DF | só "sem amigos próximos" tem em 3 ondas |
| `dados_brutos/pense_2024/Tema_12_Saude_Mental_XLSX_20260525/Tabelas 12.*.xlsx` | PeNSE 2024, Tema 12 | **13 a 17 anos** (com subgrupos 13-15 e 16-17) | Brasil + 5 regiões + 27 UFs + 27 capitais | "30 dias" (12.2-12.7) e "12 meses" (12.8) |

**Quebras estruturais entre ondas:**
- População alvo: 9° ano EF em 2012/2015/2019 → 13-17 anos em 2024. O subgrupo 13-15 anos de 2024 é proxy, mas inclui escolares fora do 9° ano.
- Janela temporal das perguntas emocionais mudou de "últimos 12 meses" (2012/2015) para "últimos 30 dias" (2019/2024). Isso **inviabiliza encadear "sozinho/sono" de 2012-15 com indicadores de 2019-24**.
- Geografia: 2019 foi divulgado **só com capitais** no Tema 12; 2012, 2015 e 2024 trazem regiões e UFs.

## 2. Matriz de pareamento por indicador

| # | Indicador | 2012 | 2015 | 2019 | 2024 | Pontos | Comparabilidade |
|---|---|---|---|---|---|---|---|
| A | **Sem amigos próximos** | ✓ `2.12.3` | ✓ `1.X.19.3` | ✓ `12.1` | ✓ `12.1` | **4** | Boa. Pergunta de estado, sem janela temporal sensível. |
| B | Sentiram-se sozinhos (12 meses) | ✓ `2.12.1` | ✓ `1.X.19.1` | — | — | **2** | Série curta 2012→2015. Janela "12 meses" não existe em 2019/24. |
| C | Perderam o sono por preocupações (12 meses) | ✓ `2.12.2` | ✓ `1.X.19.2` | — | — | **2** | Idem. |
| D | Muito preocupados com coisas do dia a dia (30d) | — | — | ✓ `12.2` | ✓ `12.2` | **2** | Série curta 2019→2024. |
| E | Tristes na maioria das vezes (30d) | — | — | ✓ `12.3` | ✓ `12.3` | **2** | Idem. |
| F | Ninguém se preocupava com eles (30d) | — | — | ✓ `12.4` | ✓ `12.4` | **2** | Idem. |
| G | Irritados, nervosos ou mal-humorados (30d) | — | — | ✓ `12.5` | ✓ `12.5` | **2** | Idem. |
| H | Vida não vale a pena ser vivida (30d) | — | — | ✓ `12.6` | ✓ `12.6` | **2** | Idem. |
| I | Autoavaliação SM negativa | — | — | ✓ `12.7` | ✓ `12.7` | **2** | Idem. |
| J | Vontade de se machucar (12 meses) | — | — | — | ✓ `12.8` | 1 | Só retrato 2024. |

**Síntese:**
- 1 indicador em série de 4 pontos (2012-2024): **sem amigos próximos**.
- 2 indicadores em série curta 2012-2015: **sozinhos**, **sono**.
- 6 indicadores em série curta 2019-2024: **preocupação, tristeza, suporte percebido, irritabilidade, desesperança, autoavaliação**.
- 1 indicador só em 2024: **autolesão**.

Total: 10 indicadores de saúde mental adolescente disponíveis, sendo **9 com algum encadeamento temporal**.

## 3. Recortes disponíveis para cada onda

Todos os indicadores nas quatro ondas têm:
- **Sexo**: Homem / Mulher
- **Dependência administrativa**: Pública / Privada
- **IC95%**: Limite inferior e superior

A PeNSE 2024 traz adicionalmente:
- **Coeficiente de variação (CV)** explicitamente
- **Subgrupos etários** (13-17, 13-15, 16-17)

**Raça/cor**: precisa verificar nas tabelas individuais (não está nas folhas SM examinadas até agora).

## 4. Geografia comum entre ondas

| Recorte | 2012 | 2015 | 2019 | 2024 | Recorte comum |
|---|---|---|---|---|---|
| Brasil | implícito | ✓ | — | ✓ | Não disponível em todas |
| Grandes Regiões | ✓ | ✓ | — | ✓ | Não disponível em 2019 |
| UFs | — | ✓ | — | ✓ | Apenas 2015 + 2024 |
| **Capitais (Total das Capitais + 26 + DF)** | ✓ | ✓ | ✓ | ✓ | **Disponível em todas as ondas** |

**Capitais é o recorte natural para qualquer série temporal de SM.** Os recortes UF e Região só podem ser explorados em alguns indicadores (sem amigos para 2012/2015/2024, e os outros 7 só em 2024).

## 5. Estrutura proposta para o protótipo (atualizada)

**Aba A — Séries históricas de saúde mental (capitais)**

Para cada indicador com 2+ pontos no tempo: linha do tempo, mapa de capitais por ano selecionado, tabela com IC95%. Mostra de uma vez:
- 1 série longa (4 pontos): sem amigos próximos
- 2 séries 2012-2015: sozinhos, sono
- 6 séries 2019-2024: preocupação, tristeza, suporte, irritabilidade, desesperança, autoavaliação

Total de 9 indicadores que se movem no tempo.

**Aba B — Retrato 2024 (mais amplo)**

PeNSE 2024 inclusive em UFs e Regiões. Painel multi-indicador com filtros de geografia, sexo, dep. admin. Inclui o indicador inédito (autolesão).

**Aba C — Nota metodológica**

- Linha do tempo da PeNSE: instrumentos, populações, amostragens.
- Tabela explicando por que cada indicador encadeia o que encadeia.
- Glossário (IC95%, CV, subgrupo etário, dep. admin).
- Discussão sobre janela temporal das perguntas ("12 meses" vs "30 dias").

## 6. Cuidados na visualização

- Sempre exibir IC95%; quando bandas se sobrepõem, evitar afirmar diferença.
- Sinalizar com símbolo (asterisco, hachura) quando CV > 25% ou > 30% (estimativa pouco confiável).
- Para a série longa, marcar visualmente a quebra de instrumento 2019 (mudança de "12 meses" para "30 dias" não afeta sem amigos próximos, mas afeta tudo o mais).
- A população 2024 (13-17 anos) é diferente do 9° ano EF; mostrar o subgrupo 13-15 anos nas comparações longitudinais e sinalizar limite.

## 7. Bug identificado na publicação IBGE: PeNSE 2024 sem_amigos UFs

A sheet **12.1.2** (sem amigos próximos, UFs) do arquivo `Tabelas 12.1.xlsx` da PeNSE 2024 está com **rótulos deslocados em relação aos valores**:

- L10 rotulada "Brasil" tem valor 6,10 (na realidade é o valor de Norte, conferido contra a sheet 12.1.1)
- L11 rotulada "Norte" tem valor 4,46 (incompatível com o agregado da região)
- Demais UFs seguem o mesmo deslocamento

Confirmamos que **só a sheet 12.1.2 é afetada**: os outros 7 indicadores (12.2.2 a 12.8.2) batem perfeitamente com suas respectivas sheets .1.

**Decisão**: descartar a sheet 12.1.2 do dataset. Para o indicador `sem_amigos` em 2024, ficamos com Brasil + 5 regiões (sheet .1) e 27 capitais (sheet .3). UFs específicas (estado) ficam indisponíveis para esse indicador em 2024.

**Recomenda-se reportar o bug ao IBGE** para correção em publicações futuras.

## 8. Dados de entrada do app (estrutura tidy planejada)

Arquivo único `dados_tratados/pense_saude_mental_long.parquet` com colunas:

| coluna | tipo | exemplos |
|---|---|---|
| `ano` | int | 2012, 2015, 2019, 2024 |
| `indicador_id` | char | "sem_amigos", "sozinho", "sono", "preocupado", "triste", "ninguem_preocupava", "irritado", "vida_nao_vale", "autoaval_sm_negativa", "autolesao" |
| `indicador_label` | char | rótulo longo |
| `janela_temporal` | char | "estado", "12 meses", "30 dias" |
| `geo_nivel` | factor | "brasil", "regiao", "uf", "capital", "total_capitais" |
| `geo_codigo` | char | código IBGE quando aplicável |
| `geo_nome` | char | nome legível |
| `grupo_idade` | factor | "9_ano_ef", "13_17", "13_15", "16_17" |
| `sexo` | factor | "total", "homem", "mulher" |
| `dep_admin` | factor | "total", "publica", "privada" |
| `valor` | double | percentual estimado |
| `ic_inf` | double | limite inferior IC95% |
| `ic_sup` | double | limite superior IC95% |
| `cv` | double | coeficiente de variação (NA se não disponível) |
| `fonte_arquivo` | char | caminho ou referência da tabela origem |
