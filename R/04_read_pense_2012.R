# 04_read_pense_2012.R
# PeNSE 2012, 9° ano EF, Tema 2.12 Saude Mental.
# 3 arquivos individuais; cada um com 1 sheet.

source(file.path("R", "00_setup.R"))
source(file.path("R", "_helpers_pense.R"))

DIR_2012 <- path(DIR_BRUTOS, "pense_2012_9ano")

ARQS_2012 <- list(
  "sozinho"          = path(DIR_2012, "tab2.12.1.xls"),
  "sono_preocupacao" = path(DIR_2012, "tab2.12.2.xls"),
  "sem_amigos"       = path(DIR_2012, "tab2.12.3.xls")
)

ler_2012_arquivo <- function(arq, ind_id) {
  # Cada arquivo tem 1 sheet
  sheets <- excel_sheets(arq)
  sh <- sheets[[1]]
  df <- ler_pense_layout_padrao(arq, sh)
  # Conserta rotulo fragmentado: linha "Total dos Municipios" (so label) e
  # linha "das Capitais" com os valores -> renomear pra "Total das Capitais".
  # No PeNSE 2012, "Total das Capitais" foi quebrado em 2 linhas
  # ("Total dos Municípios" / "das Capitais"). Conforme o arquivo, ora a primeira
  # ora a segunda recebe os valores. Renomeamos ambas para "Total das Capitais";
  # a linha sem valores e descartada pelo filtro do helper.
  df <- df %>%
    mutate(geo_nome = case_when(
      str_detect(geo_nome, regex("^Total dos Munic", TRUE)) ~ "Total das Capitais",
      str_detect(geo_nome, regex("^das Capitais$",   TRUE)) ~ "Total das Capitais",
      TRUE ~ geo_nome
    )) %>%
    mutate(ano = 2012L, indicador_id = ind_id,
           fonte_arquivo = basename(arq), cv = NA_real_,
           geo_nivel_raw = "misto")
  df
}

dados_2012 <- imap_dfr(ARQS_2012, function(arq, ind_id) {
  cat("[2012] indicador:", ind_id, "arquivo:", basename(arq), "\n")
  ler_2012_arquivo(arq, ind_id)
})

cat("[2012] Linhas:", nrow(dados_2012), "\n")
cat("[2012] Por indicador:\n"); print(table(dados_2012$indicador_id))
cat("[2012] Snapshot:\n"); print(head(dados_2012, 5))
cat("[2012] geo_nome distintos (esperado: Total + 5 regioes + 26 capitais + DF):\n")
print(dados_2012 %>% distinct(geo_nome) %>% pull(geo_nome))
saveRDS(dados_2012, file.path(DIR_TIDY, "_snap_2012_sm.rds"))
