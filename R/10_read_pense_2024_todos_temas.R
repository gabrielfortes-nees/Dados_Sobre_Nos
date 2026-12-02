# 10_read_pense_2024_todos_temas.R
# Le as tabelas por UF (abas X.Y.2) dos 19 temas da PeNSE 2024, em qualquer layout:
#   - blocos de 3 colunas (% / IC inf / IC sup), rotulados no cabecalho
#   - rotulo do bloco = segmento (Total, Homem, Mulher, Publica, Privada)
#     ou categoria de resposta (ex.: "Mae e pai", "So mae") em distribuicoes
#   - aba 1.1.2 e de totais (Total / CV) e vira o arquivo de populacao
# Saidas em dados_tratados/: pense2024_uf_todos_temas.parquet,
# pense2024_uf_populacao.parquet e _log_abas_puladas.csv

source("R/00_setup.R")
source("R/_helpers_pense.R")

DIR_24 <- path(DIR_BRUTOS, "pense_2024")
GUIA   <- path(DIR_24, "Guia_Tabelas_PeNSE_2024_20260525.xlsx")

guia <- map_dfr(excel_sheets(GUIA), function(sh) {
  g <- suppressMessages(read_excel(GUIA, sheet = sh, col_names = FALSE, col_types = "text"))
  tibble(tema_nome = str_squish(g[[1]][1]), aba = str_squish(g[[1]]), titulo = str_squish(g[[2]]))
}) %>% filter(str_detect(aba, "^\\d+\\.\\d+\\.2$"))

SEGMENTOS <- c("Total" = "total", "Homem" = "homem", "Mulher" = "mulher",
               "Pública" = "publica", "Privada" = "privada")
IGNORAR_ROTULO <- regex("^(Pe[nr]cen|Intervalo|Limite|Sexo$|Dependência|Total$|CV|Grupos de idade)", TRUE)

ler_aba_generica <- function(arquivo, sheet, largura = 3) {
  raw <- suppressMessages(read_excel(arquivo, sheet = sheet, col_names = FALSE,
                                     col_types = "text", .name_repair = "minimal"))
  raw <- as.data.frame(raw, stringsAsFactors = FALSE)
  raw[] <- lapply(raw, function(x) str_squish(replace_na(x, "")))

  marca <- if (largura == 3) "^Limite superior$" else "^CV"
  fim <- which(apply(raw, 1, function(r) any(str_detect(r, regex(marca, TRUE)))))[1]
  if (is.na(fim)) stop("cabecalho nao identificado")
  cab <- raw[2:fim, , drop = FALSE]

  corpo <- raw[(fim + 1):nrow(raw), , drop = FALSE]
  ncol_dados <- max(which(colSums(nchar(as.matrix(corpo)) > 0) > 0))
  inicios <- seq(2, ncol_dados, by = largura)

  # Celulas mescladas: o rotulo so aparece na 1a coluna do grupo; preenche para a direita
  # ate o proximo rotulo da mesma linha (como o Excel exibe)
  # O preenchimento para quando uma linha acima abre um grupo novo naquela coluna.
  orig  <- as.matrix(cab[, 2:ncol_dados, drop = FALSE])
  # Bug IBGE (ex.: 11.3.2): rotulo de segmento repetido na mesma linha, deslocado um grupo
  # para a esquerda. Mantem so a ultima ocorrencia.
  # So vale dentro do mesmo grupo-pai (repeticao entre grupos diferentes e legitima).
  for (i in seq_len(nrow(orig))[-1]) {
    fronteira <- apply(orig[seq_len(i - 1), , drop = FALSE], 2, function(x) any(nzchar(x)))
    grupo <- cumsum(fronteira)
    for (g in unique(grupo)) {
      cols <- which(grupo == g)
      labs <- orig[i, cols]
      for (lab in intersect(names(SEGMENTOS), labs[duplicated(labs) & nzchar(labs)])) {
        pos <- cols[labs == lab]
        orig[i, head(pos, -1)] <- ""
        message(sprintf("[aviso IBGE] %s: rotulo '%s' repetido no mesmo grupo; mantida a ultima ocorrencia", sheet, lab))
      }
    }
  }
  cab_m <- orig
  for (i in seq_len(nrow(cab_m))) {
    atual <- ""
    for (k in seq_len(ncol(cab_m))) {
      abre_grupo <- i > 1 && any(nzchar(orig[seq_len(i - 1), k]))
      if (nzchar(orig[i, k])) atual <- orig[i, k]
      else if (abre_grupo) atual <- ""
      cab_m[i, k] <- atual
    }
  }
  # Categoria = rotulos das linhas que distinguem blocos (valores diferentes entre blocos),
  # de cima para baixo. Linhas constantes (titulo da tabela) e de segmento ficam de fora.
  M <- cab_m[, inicios - 1, drop = FALSE]
  eh_lab_cat <- function(x) nzchar(x) & !(x %in% names(SEGMENTOS)) & !str_detect(x, IGNORAR_ROTULO)
  linhas_cat <- which(apply(M, 1, function(r) { v <- r[eh_lab_cat(r)]; length(unique(v)) > 1 }))

  rotulos <- map_dfr(seq_along(inicios), function(b) {
    col <- M[, b]
    seg <- "total"
    for (lab in rev(col[nzchar(col)])) if (lab %in% names(SEGMENTOS) && seg == "total") seg <- SEGMENTOS[[lab]]
    partes <- col[linhas_cat][eh_lab_cat(col[linhas_cat])]
    tibble(j = inicios[b], segmento = seg,
           categoria = if (length(partes)) paste(partes, collapse = " | ") else NA_character_)
  })

  manter <- nzchar(corpo[[1]]) &
    !str_detect(corpo[[1]], regex("^(Fonte|Nota|Estima|Grandes Regi)", TRUE))
  dados <- corpo[manter, , drop = FALSE]

  map_dfr(seq_len(nrow(rotulos)), function(k) {
    j <- rotulos$j[k]
    num <- function(x) suppressWarnings(as.numeric(x))
    tibble(geo_nome = dados[[1]],
           segmento = rotulos$segmento[k],
           categoria = rotulos$categoria[k],
           valor  = num(dados[[j]]),
           ic_inf = if (largura == 3) num(dados[[j + 1]]) else NA_real_,
           ic_sup = if (largura == 3) num(dados[[j + 2]]) else NA_real_,
           cv     = if (largura == 2) num(dados[[j + 1]]) else NA_real_)
  }) %>% filter(!is.na(valor))
}

pastas   <- dir_ls(DIR_24, type = "directory", regexp = "Tema_\\d+")
arquivos <- dir_ls(pastas, regexp = "/[^~/][^/]*\\.xlsx$")

log_pulo <- list()
res <- map_dfr(arquivos, function(f) {
  abas <- excel_sheets(f)
  map_dfr(abas[str_detect(abas, "^\\d+\\.\\d+\\.2$") & abas != "1.1.2"], function(sh) {
    tryCatch({
      v <- ler_aba_generica(f, sh)
      if (paste0(sh, " (CV)") %in% abas) {
        cv <- ler_aba_generica(f, paste0(sh, " (CV)"), largura = 2) %>%
          select(geo_nome, segmento, categoria, cv)
        v <- v %>% select(-cv) %>% left_join(cv, by = c("geo_nome", "segmento", "categoria"))
      }
      v %>% mutate(aba = sh, arquivo = path_file(f))
    }, error = function(e) {
      log_pulo[[length(log_pulo) + 1]] <<- tibble(arquivo = path_file(f), aba = sh, erro = conditionMessage(e))
      NULL
    })
  })
})

add_geo <- function(d) bind_cols(d, as_tibble(classificar_geo(d$geo_nome, rep("uf", nrow(d)))))

res <- res %>% add_geo() %>%
  left_join(guia, by = "aba") %>%
  mutate(tema = as.integer(str_extract(aba, "^\\d+")),
         # Indicadores de subpopulacao: o denominador nao e o total de escolares
         subpopulacao = str_detect(titulo, regex("dentre|escolares mulheres|escolares homens", TRUE))) %>%
  select(tema, tema_nome, aba, titulo, subpopulacao, nivel, codigo, nome, segmento, categoria,
         valor, ic_inf, ic_sup, cv, arquivo)

pop <- ler_aba_generica(path(DIR_24, "Tema_01_Informacoes_Gerais_XLSX_20260525", "Tabelas 1.1.xlsx"),
                        "1.1.2 (CV)", largura = 2) %>%
  add_geo() %>% select(nivel, codigo, nome, segmento, pop_estimada = valor, pop_cv = cv)

write_parquet(res, path(DIR_TIDY, "pense2024_uf_todos_temas.parquet"))
readr::write_csv(res, path(DIR_TIDY, "pense2024_uf_todos_temas.csv"))
write_parquet(pop, path(DIR_TIDY, "pense2024_uf_populacao.parquet"))
readr::write_csv(bind_rows(log_pulo), path(DIR_TIDY, "_log_abas_puladas.csv"))

cat("[10] abas lidas:", n_distinct(res$aba), " puladas:", length(log_pulo), " linhas:", nrow(res), "\n")
print(count(res, nivel)); print(count(res, segmento))
