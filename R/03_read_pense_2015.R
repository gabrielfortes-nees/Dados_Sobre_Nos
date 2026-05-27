# 03_read_pense_2015.R
# PeNSE 2015 Amostra 1 (9° ano EF), Tema 19 Saude Mental.
# Sheets em pares (uf+regiao | capital) para cada um dos 3 indicadores.

source(file.path("R", "00_setup.R"))
source(file.path("R", "_helpers_pense.R"))

ARQ_2015 <- path(DIR_BRUTOS, "pense_2015_9ano", "Amostra_1_Tema_19_Saude_Mental.xls")

IND_2015 <- c(
  "1" = "sozinho",
  "2" = "sono_preocupacao",
  "3" = "sem_amigos"
)

ler_2015 <- function() {
  out <- list()
  for (i in seq_along(IND_2015)) {
    n  <- names(IND_2015)[i]
    id <- IND_2015[[i]]
    sh_ufreg <- paste0("1.1.19.", n)
    sh_cap   <- paste0("1.2.19.", n)
    cat("[2015] indicador", id, "sheets:", sh_ufreg, "+", sh_cap, "\n")
    df_a <- ler_pense_layout_padrao(ARQ_2015, sh_ufreg) %>% mutate(geo_nivel_raw = "uf_regiao")
    df_b <- ler_pense_layout_padrao(ARQ_2015, sh_cap)   %>% mutate(geo_nivel_raw = "capital")
    out[[i]] <- bind_rows(df_a, df_b) %>%
      mutate(ano = 2015L, indicador_id = id,
             fonte_arquivo = basename(ARQ_2015), cv = NA_real_)
  }
  bind_rows(out)
}

dados_2015 <- ler_2015()
cat("[2015] Linhas:", nrow(dados_2015), "\n")
cat("[2015] Por indicador:\n"); print(table(dados_2015$indicador_id))
cat("[2015] Por nivel raw:\n"); print(table(dados_2015$geo_nivel_raw))
cat("[2015] Snapshot:\n"); print(head(dados_2015, 5))
saveRDS(dados_2015, file.path(DIR_TIDY, "_snap_2015_sm.rds"))
