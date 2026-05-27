# Dados Sobre Nós

App web com tabelas agregadas da **Pesquisa Nacional de Saúde do Escolar (PeNSE/IBGE)** em série histórica. Protótipo focado em **saúde mental adolescente · Alagoas em contexto · PeNSE 2019 → 2024**.

## Como rodar localmente

Pré-requisitos: R 4.5+, pandoc (apenas se for gerar relatórios).

```r
# Instalar pacotes (rodar uma vez)
install.packages(c("shiny","bslib","arrow","dplyr","tidyr","stringr",
                   "forcats","scales","ggplot2","ggiraph","reactable",
                   "readxl","janitor","purrr","htmltools","fs","openxlsx"))

# Rodar o app
shiny::runApp("app", launch.browser = TRUE)
```

O app carrega o parquet pronto em `dados_tratados/pense_saude_mental_long.parquet`. Se quiser regenerar a partir dos arquivos brutos do IBGE, ver seção **Reprodutibilidade** abaixo.

## Status

Em construção. Estratégia faseada:

- **Fase 1 (em curso)**: app baseado em tabelas agregadas publicadas pelo IBGE. 7 indicadores de saúde mental que chegam em 2024.
- **Fase 2 (planejada)**: microdados PeNSE 2009–2024 com pacote `survey`/`srvyr`, declarar desenho amostral, validar reproduzindo tabelas IBGE, adicionar aba **Desigualdades** com cruzamentos por raça/cor e interseccionais (não disponíveis nas tabelas publicadas).

## Estrutura

```
Dados_Sobre_Nos/
├── R/                           Scripts de leitura, tido e combinação
│   ├── 00_setup.R               Pacotes, paths, dicionários
│   ├── _helpers_pense.R         Funções de leitura genéricas
│   ├── 01_read_pense_2024.R     Onda 2024
│   ├── 02_read_pense_2019.R     Onda 2019
│   ├── 03_read_pense_2015.R     Onda 2015 (Amostra 1)
│   ├── 04_read_pense_2012.R     Onda 2012
│   ├── 05_read_consolidado.R    Consolidado longitudinal 2009–2019 (Tema 3)
│   └── 06_combine.R             Junta tudo, dedupe, exporta parquet
├── app/                         App Shiny
│   ├── app.R                    Interface + servidor
│   └── www/custom.css           Tema visual
├── dados_brutos/                Tabelas publicadas IBGE (xls/xlsx grandes ignorados pelo git)
├── dados_tratados/
│   ├── pense_saude_mental_long.parquet   Dataset tidy (entrada do app)
│   └── pense_saude_mental_long.csv       Mesmo conteúdo em CSV (inspeção humana)
├── output/                      Documentação metodológica
│   ├── MAPA_COMPARABILIDADE_SAUDE_MENTAL.md
│   └── SESSAO_*.md              Histórico de sessões
└── README.md
```

## Fontes

| Fonte | Onda | População | Geografia |
|---|---|---|---|
| Tema 2.12 (3 arquivos) | PeNSE 2012 | 9° ano EF | Regiões + 26 capitais + DF |
| Amostra 1 Tema 19 | PeNSE 2015 | 9° ano EF | Regiões + 27 UFs + 27 capitais |
| Tema 12 | PeNSE 2019 | 9° ano EF | 27 capitais (+ Total) |
| Tema 12 | PeNSE 2024 | 13–17 anos | Brasil + 5 regiões + 27 UFs + 27 capitais |
| Tema 3 (3.1) | Consolidado longitudinal 2009–2019 | 9° ano EF | Capitais com sexo e dep. admin |

Os microdados de 2009, 2012, 2015 (A1+A2), 2019 e 2024 (~340 MB CSV bruto) podem ser baixados do portal do IBGE: <https://www.ibge.gov.br/estatisticas/sociais/saude/9134-pesquisa-nacional-de-saude-do-escolar.html>. Não estão no repositório (apenas os dicionários, que são pequenos).

## Indicadores no protótipo

7 indicadores de saúde mental presentes em 2024:

1. Sem amigos próximos (única série com 4 pontos: 2012/15/19/24; consolidado longitudinal)
2. Muito preocupado nos 30 dias anteriores (2019, 2024)
3. Triste nos 30 dias anteriores (2019, 2024)
4. Ninguém se preocupava com ele(a) nos 30 dias anteriores (2019, 2024)
5. Irritado, nervoso ou mal-humorado nos 30 dias anteriores (2019, 2024)
6. Vida não vale a pena nos 30 dias anteriores (2019, 2024)
7. Autoavaliação em saúde mental negativa nos 30 dias anteriores (2019, 2024)

## Aviso metodológico

A PeNSE mudou a população alvo entre as ondas (9° ano EF em 2012/15/19; 13–17 anos em 2024) e a janela temporal das perguntas emocionais (12 meses até 2015; 30 dias a partir de 2019). Esses cortes são detalhados em [`output/MAPA_COMPARABILIDADE_SAUDE_MENTAL.md`](output/MAPA_COMPARABILIDADE_SAUDE_MENTAL.md).

A sheet `12.1.2` do arquivo `Tabelas 12.1.xlsx` da PeNSE 2024 publicada pelo IBGE tem **rótulos de UFs deslocados em relação aos valores** (bug confirmado contra a sheet `12.1.1`). Para "sem amigos próximos" em 2024 ficamos sem UFs específicas; o `R/01_read_pense_2024.R` pula essa sheet.

## Reprodutibilidade

Para regenerar o parquet a partir das tabelas brutas:

```bash
cd Dados_Sobre_Nos
Rscript R/06_combine.R     # roda os 5 leitores em sequência e exporta parquet
```

As tabelas brutas precisam estar em `dados_brutos/pense_*/` (não vão pro GitHub por causa do tamanho; baixar do IBGE). Validação automática reproduz três valores publicados como teste de sanidade (logs no terminal).

## Princípios

- **Transparência de comparabilidade**: cada indicador exibido carrega nota sobre o que mudou entre ondas.
- **Tom neutro descritivo**: títulos descritivos, sem afirmação causal.
- **Incerteza visível**: IC95% no tooltip e nas tabelas.

## Licença

Código aberto. Dados públicos do IBGE.
