# 11_json_painel_alagoas.R
# Monta o JSON do painel Alagoas a partir de:
#   - pense2024_uf_todos_temas.parquet (tabelas IBGE por UF: Alagoas, Brasil, Nordeste, faixa entre UFs, sexo, rede)
#   - pense2024_uf_populacao.parquet   (total estimado de estudantes, p/ contagens)
#   - pense2024_al_idade_raca.parquet  (se existir: idade e cor/raca calculados dos microdados,
#                                        so indicadores validados contra o IBGE)
# Dois tipos de indicador:
#   "simples": um percentual (categoria NA)
#   "opcoes" : varias respostas (categoria preenchida); "distribuicao" = somam 100%
# Saida: output/painel_alagoas/dados_al.json e painel_alagoas.html (dados embutidos).

source("R/00_setup.R")
suppressMessages(library(jsonlite))

d   <- read_parquet(path(DIR_TIDY, "pense2024_uf_todos_temas.parquet"))
pop <- read_parquet(path(DIR_TIDY, "pense2024_uf_populacao.parquet"))
arq_grupos <- path(DIR_TIDY, "pense2024_al_idade_raca.parquet")
grupos <- if (file_exists(arq_grupos)) read_parquet(arq_grupos) else NULL
if (!is.null(grupos)) {
  # so o 1o indicador das abas com varios (sub 1); nomes como aparecem no painel
  grupos <- grupos %>% filter(sub == 1) %>%
    mutate(grupo = recode(grupo, "13-15" = "13 a 15 anos", "16-17" = "16 e 17 anos",
                          branca = "Branca", preta = "Preta", parda = "Parda",
                          amarela = "Amarela", indigena = "Indígena"))
}

# Correcao do bug IBGE (valores desalinhados dos rotulos em 12.1.2 e 13.9.2):
# a linha geral dessas abas e substituida pelo recalculo dos microdados (R/13).
arq_corr <- path(DIR_TIDY, "pense2024_correcoes_microdados.parquet")
if (file_exists(arq_corr)) {
  corr <- read_parquet(arq_corr)
  base_corr <- d %>% filter(aba %in% corr$aba, is.na(categoria)) %>%
    distinct(tema, tema_nome, aba, titulo, subpopulacao, arquivo)
  d <- d %>% filter(!(aba %in% corr$aba & is.na(categoria))) %>%
    bind_rows(corr %>% left_join(base_corr, by = "aba") %>% mutate(categoria = NA_character_))
}

rotulo_curto <- function(t) {
  t %>%
    str_remove("^Tabela [0-9.]+ - ") %>%
    str_remove("^(Distribuição percentual|Percentual) de escolares (mulheres |homens )?de 13 a 17 anos,? ") %>%
    str_remove(",? (por sexo|por dependência|com indicação).*$") %>%
    str_remove("^(que|por) ") %>%
    str_squish() %>%
    { paste0(toupper(substr(., 1, 1)), substr(., 2, nchar(.))) }
}

est <- function(s) list(v = s$valor, li = s$ic_inf, ls = s$ic_sup, cv = s$cv)
por_seg <- function(df) {
  if (!nrow(df)) return(NULL)
  setNames(lapply(split(df, df$segmento), function(s) est(s[1, ])), sort(unique(df$segmento)))
}

meta <- d %>% distinct(tema, tema_nome, aba, titulo, subpopulacao) %>%
  mutate(tema_nome = str_remove(tema_nome, "^\\d+ - "),
         rotulo = rotulo_curto(titulo),
         distribuicao = str_detect(titulo, "^Distribuição percentual"))

# Contagem (nº de estudantes) so quando o denominador e o total de escolares.
# Em perguntas com varias respostas, o percentual costuma ser "entre quem fez X" (ex.: 2.13.2,
# motivos da humilhacao): so liberamos a contagem p/ distribuicoes explicitas de todos os escolares.
tem_cat <- d %>% group_by(aba) %>% summarise(tem_cat = any(!is.na(categoria)), .groups = "drop")
meta <- meta %>% left_join(tem_cat, by = "aba") %>%
  mutate(subpopulacao = subpopulacao |
           (tem_cat & !str_detect(titulo, "^Distribuição percentual de escolares de 13 a 17 anos,? por ")))

# Todas as UFs (aba "Dados gerais"), em ordem fixa: por segmento, 27 x [valor, ic_inf, ic_sup, cv]
UF_ORDEM <- d %>% filter(nivel == "uf") %>% distinct(codigo, nome) %>%
  mutate(cod = as.integer(codigo)) %>% arrange(cod)
# Nomes com acento para exibicao
NOME_UF <- list("11"="Rondônia","12"="Acre","13"="Amazonas","14"="Roraima","15"="Pará","16"="Amapá","17"="Tocantins",
  "21"="Maranhão","22"="Piauí","23"="Ceará","24"="Rio Grande do Norte","25"="Paraíba","26"="Pernambuco","27"="Alagoas",
  "28"="Sergipe","29"="Bahia","31"="Minas Gerais","32"="Espírito Santo","33"="Rio de Janeiro","35"="São Paulo",
  "41"="Paraná","42"="Santa Catarina","43"="Rio Grande do Sul","50"="Mato Grosso do Sul","51"="Mato Grosso",
  "52"="Goiás","53"="Distrito Federal")
uf_mat <- function(df) {
  df <- filter(df, nivel == "uf")
  if (!nrow(df)) return(NULL)
  lapply(split(df, df$segmento), function(s) {
    s <- s[match(UF_ORDEM$nome, s$nome), ]
    lapply(seq_len(nrow(s)), function(k) c(s$valor[k], s$ic_inf[k], s$ic_sup[k], s$cv[k]))
  })
}

grupo_json <- function(a) {
  if (is.null(grupos)) return(NULL)
  g <- grupos %>% filter(aba == a)
  if (!nrow(g)) return(NULL)
  lapply(split(g, g$grupo_tipo), function(gt)
    lapply(split(gt, gt$grupo), function(gg) {
      al <- filter(gg, geo == "Alagoas"); br <- filter(gg, geo == "Brasil")
      list(al = if (nrow(al)) c(est(al[1, ]), n = al$n[1]) else NULL,
           br = if (nrow(br)) est(br[1, ]) else NULL)
    }))
}

indicadores <- lapply(seq_len(nrow(meta)), function(i) {
  m <- meta[i, ]
  x <- filter(d, aba == m$aba)
  base <- list(id = m$aba, tema = m$tema, tema_nome = m$tema_nome, rotulo = m$rotulo,
               titulo = m$titulo, subpop = m$subpopulacao)
  if (all(is.na(x$categoria))) {
    ufs <- filter(x, nivel == "uf", segmento == "total")
    c(base, list(tipo = "simples",
                 al = por_seg(filter(x, nome == "Alagoas")),
                 br = por_seg(filter(x, nivel == "brasil")),
                 ne = por_seg(filter(x, nome == "Nordeste")),
                 ufs = setNames(as.list(ufs$valor), unlist(NOME_UF[as.character(as.integer(ufs$codigo))])),
                 uf = uf_mat(x),
                 grupos = grupo_json(m$aba)))
  } else {
    # Abas mistas (ex.: 13.9.2): percentual geral (categoria NA) + detalhamento por opcao
    cats <- unique(x$categoria)
    cats <- c(cats[is.na(cats)], cats[!is.na(cats)])
    c(base, list(tipo = "opcoes", distribuicao = m$distribuicao, misto = any(is.na(cats)),
      opcoes = lapply(cats, function(ct) {
        if (is.na(ct)) {
          xc <- filter(x, is.na(categoria))
          return(list(rot = "Percentual geral", grupo = NULL,
                      al = por_seg(filter(xc, nome == "Alagoas")), br = por_seg(filter(xc, nivel == "brasil")),
                      uf = uf_mat(xc)))
        }
        xc <- filter(x, categoria == ct)
        partes <- str_split(ct, fixed(" | "))[[1]]
        list(rot = tail(partes, 1),
             grupo = if (length(partes) > 1) paste(head(partes, -1), collapse = " | ") else NULL,
             al = por_seg(filter(xc, nome == "Alagoas")),
             br = por_seg(filter(xc, nivel == "brasil")),
             uf = uf_mat(xc))
      })))
  }
})

popl <- pop %>% filter(nome %in% c("Alagoas", "Brasil", "Nordeste")) %>%
  mutate(chave = case_when(nome == "Alagoas" ~ "al", nome == "Brasil" ~ "br", TRUE ~ "ne"))
pop_json <- lapply(split(popl, popl$chave), function(p) setNames(as.list(p$pop_estimada), p$segmento))
pop_uf <- pop %>% filter(nivel == "uf")
pop_json$uf <- lapply(split(pop_uf, pop_uf$segmento), function(p) p$pop_estimada[match(UF_ORDEM$nome, p$nome)])

saida <- list(
  gerado_em = format(Sys.Date(), "%d/%m/%Y"),
  fonte = "IBGE, Pesquisa Nacional de Saúde do Escolar (PeNSE) 2024: tabelas por Unidade da Federação (versão de 25/05/2026) e microdados (versão de 04/05/2026)",
  populacao = pop_json,
  ufs = lapply(seq_len(nrow(UF_ORDEM)), function(k) list(nome = NOME_UF[[as.character(UF_ORDEM$cod[k])]], cod = UF_ORDEM$cod[k],
               regiao = c("Norte","Nordeste","Sudeste","Sul","Centro-Oeste")[UF_ORDEM$cod[k] %/% 10])),
  indicadores = indicadores
)

dir_out <- path(DIR_OUT, "painel_alagoas"); dir_create(dir_out)
json <- toJSON(saida, auto_unbox = TRUE, digits = 3, na = "null", null = "null")
writeLines(json, path(dir_out, "dados_al.json"))

tpl  <- paste(readLines(path(dir_out, "_template.html"), encoding = "UTF-8"), collapse = "\n")
html <- sub("/*__DADOS__*/", paste0("const DADOS = ", json, ";"), tpl, fixed = TRUE)
writeLines(html, path(dir_out, "painel_alagoas.html"), useBytes = TRUE)
cat("[11] indicadores:", length(indicadores),
    " simples:", sum(sapply(indicadores, `[[`, "tipo") == "simples"),
    " com idade/raca:", sum(!sapply(indicadores, function(i) is.null(i$grupos))),
    " ->", path(dir_out, "painel_alagoas.html"), "\n")

# Publicado DENTRO do portal xdG:Lab (repo gabrielfortes-xdglab.github.io, pasta paineis/pense-alagoas/).
# Para atualizar o que esta no ar: rodar este script, depois commit + push no repo Dados_e_Narrativa.
dir_portal <- path_expand("~/Documents/Claude/Projects/Dados_e_Narrativa/paineis/pense-alagoas")
if (dir_exists(dir_portal)) {
  file_copy(path(dir_out, "painel_alagoas.html"), path(dir_portal, "index.html"), overwrite = TRUE)
  cat("[11] copiado para o portal:", path(dir_portal, "index.html"), "\n")
}
