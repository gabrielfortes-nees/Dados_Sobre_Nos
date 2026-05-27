# 00_setup.R
# Carrega pacotes e define caminhos do projeto.

suppressPackageStartupMessages({
  library(readxl)
  library(dplyr)
  library(tidyr)
  library(janitor)
  library(stringr)
  library(purrr)
  library(arrow)
  library(tibble)
  library(fs)
})

PROJ_ROOT  <- path_expand("~/Documents/Claude/Projects/Dados_Sobre_Nos")
DIR_BRUTOS <- path(PROJ_ROOT, "dados_brutos")
DIR_TIDY   <- path(PROJ_ROOT, "dados_tratados")
DIR_OUT    <- path(PROJ_ROOT, "output")
DIR_APP    <- path(PROJ_ROOT, "app")
dir_create(DIR_TIDY); dir_create(DIR_OUT); dir_create(DIR_APP)

# Identificadores estaveis dos 10 indicadores de saude mental
INDICADORES_SM <- tribble(
  ~indicador_id,           ~indicador_label,                                                        ~janela_temporal,
  "sem_amigos",            "Nao tem amigos proximos",                                                "estado",
  "sozinho",               "Sentiu-se sozinho na maioria das vezes ou sempre",                       "12 meses",
  "sono_preocupacao",      "Perdeu o sono por preocupacoes na maioria das vezes ou sempre",         "12 meses",
  "preocupado",            "Muito preocupado com coisas do dia a dia na maioria das vezes/sempre",  "30 dias",
  "triste",                "Triste na maioria das vezes ou sempre",                                  "30 dias",
  "ninguem_preocupava",    "Sentiu que ninguem se preocupava com ele(a) na maioria das vezes/sempre","30 dias",
  "irritado",              "Irritado, nervoso ou mal-humorado na maioria das vezes ou sempre",       "30 dias",
  "vida_nao_vale",         "Sentiu que a vida nao vale a pena ser vivida na maioria das vezes/sempre","30 dias",
  "autoaval_sm_negativa",  "Autoavaliacao em saude mental foi negativa",                             "30 dias",
  "autolesao",             "Sentiu vontade de se machucar de proposito",                             "12 meses"
)

# Codigos IBGE de UFs e capitais
UF_LISTA <- tribble(
  ~uf_codigo, ~uf_nome,             ~regiao,         ~capital_nome,
  "11", "Rondonia",           "Norte",         "Porto Velho",
  "12", "Acre",               "Norte",         "Rio Branco",
  "13", "Amazonas",           "Norte",         "Manaus",
  "14", "Roraima",            "Norte",         "Boa Vista",
  "15", "Para",               "Norte",         "Belem",
  "16", "Amapa",              "Norte",         "Macapa",
  "17", "Tocantins",          "Norte",         "Palmas",
  "21", "Maranhao",           "Nordeste",      "Sao Luis",
  "22", "Piaui",              "Nordeste",      "Teresina",
  "23", "Ceara",              "Nordeste",      "Fortaleza",
  "24", "Rio Grande do Norte","Nordeste",      "Natal",
  "25", "Paraiba",            "Nordeste",      "Joao Pessoa",
  "26", "Pernambuco",         "Nordeste",      "Recife",
  "27", "Alagoas",            "Nordeste",      "Maceio",
  "28", "Sergipe",            "Nordeste",      "Aracaju",
  "29", "Bahia",              "Nordeste",      "Salvador",
  "31", "Minas Gerais",       "Sudeste",       "Belo Horizonte",
  "32", "Espirito Santo",     "Sudeste",       "Vitoria",
  "33", "Rio de Janeiro",     "Sudeste",       "Rio de Janeiro",
  "35", "Sao Paulo",          "Sudeste",       "Sao Paulo",
  "41", "Parana",             "Sul",           "Curitiba",
  "42", "Santa Catarina",     "Sul",           "Florianopolis",
  "43", "Rio Grande do Sul",  "Sul",           "Porto Alegre",
  "50", "Mato Grosso do Sul", "Centro-Oeste",  "Campo Grande",
  "51", "Mato Grosso",        "Centro-Oeste",  "Cuiaba",
  "52", "Goias",              "Centro-Oeste",  "Goiania",
  "53", "Distrito Federal",   "Centro-Oeste",  "Brasilia"
)

# Funcao helper: padroniza nomes de capitais que aparecem com acentos diferentes
normalizar_geo <- function(x) {
  x %>%
    str_squish() %>%
    stringi::stri_trans_general("Latin-ASCII") %>%
    str_replace_all("[^[:alnum:] -]", "")
}

cat("[setup] Pacotes carregados. PROJ_ROOT =", PROJ_ROOT, "\n")
