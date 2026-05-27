# 05_read_consolidado.R
# PeNSE consolidado 2009-2019 (9° ano EF), Tema 3 Saude Mental.
# Sheet 3.1 = "sem amigos proximos" em capitais (Total das Capitais + 26 cap + DF)
# 3 anos: 2012, 2015, 2019. 5 blocos: Total / Homem / Mulher / Publica / Privada.

source(file.path("R", "00_setup.R"))
source(file.path("R", "_helpers_pense.R"))

ARQ_CONS <- path(DIR_BRUTOS, "pense_2009_2019_9ano", "Tema_03_Saude_Mental.xls")

ler_consolidado_31 <- function() {
  raw <- suppressMessages(read_excel(ARQ_CONS, sheet = "3.1", col_names = FALSE,
                                     col_types = "text", .name_repair = "minimal"))
  raw <- as.data.frame(raw, stringsAsFactors = FALSE)

  # Localiza fim do cabecalho via "Limite superior"
  fim_cabecalho <- NA_integer_
  for (i in seq_len(nrow(raw))) {
    vec <- as.character(unlist(raw[i, ]))
    if (any(str_detect(replace_na(vec, ""), regex("Limite\\s+superior", TRUE)))) {
      fim_cabecalho <- i; break
    }
  }
  if (is.na(fim_cabecalho)) stop("Cabecalho nao identificado no consolidado")
  i0 <- fim_cabecalho + 1

  dados <- raw[i0:nrow(raw), 1:46, drop = FALSE]
  # Define nomes: geo, depois 5 blocos x 3 anos x 3 medidas
  blocos <- c("Total", "Homem", "Mulher", "Publica", "Privada")
  anos   <- c(2012L, 2015L, 2019L)
  medidas <- c("v", "li", "ls")
  col_nomes <- c("geo_nome",
                 as.vector(outer(medidas, anos, paste, sep="_")) %>%
                   # cria "v_2012","li_2012","ls_2012","v_2015",...
                   { . } %>% { vec <- .; rep(vec, length(blocos)) } %>%
                   { paste(rep(blocos, each = length(anos)*length(medidas)), ., sep="_") }
  )
  colnames(dados) <- col_nomes

  dados <- dados %>%
    filter(!is.na(geo_nome), nzchar(str_squish(geo_nome))) %>%
    filter(!str_detect(geo_nome, regex("^Fonte|^Nota|^Estima", TRUE))) %>%
    mutate(across(-geo_nome, ~ suppressWarnings(as.numeric(.)))) %>%
    filter(if_any(-geo_nome, ~ !is.na(.)))  # tira linhas todas NA

  # Pivot: cada coluna eh "Bloco_medida_ano"
  long <- dados %>%
    pivot_longer(-geo_nome,
                 names_to = c("bloco", "medida", "ano"),
                 names_sep = "_") %>%
    pivot_wider(names_from = medida, values_from = value) %>%
    rename(valor = v, ic_inf = li, ic_sup = ls) %>%
    mutate(ano = as.integer(ano),
           sexo = case_when(bloco == "Total"  ~ "total",
                            bloco == "Homem"  ~ "homem",
                            bloco == "Mulher" ~ "mulher",
                            TRUE              ~ "total"),
           dep_admin = case_when(bloco == "Publica" ~ "publica",
                                 bloco == "Privada" ~ "privada",
                                 TRUE               ~ "total"),
           grupo_idade_marcador = NA_character_,
           indicador_id = "sem_amigos",
           fonte_arquivo = basename(ARQ_CONS),
           geo_nivel_raw = "capital",
           cv = NA_real_) %>%
    select(geo_nome, grupo_idade_marcador, sexo, dep_admin,
           valor, ic_inf, ic_sup, ano, indicador_id,
           fonte_arquivo, geo_nivel_raw, cv)
  long
}

dados_cons <- ler_consolidado_31()
cat("[cons] Linhas:", nrow(dados_cons), "\n")
cat("[cons] Por ano:\n"); print(table(dados_cons$ano))
cat("[cons] geo distintos:", length(unique(dados_cons$geo_nome)), "\n")
cat("[cons] Snapshot:\n"); print(head(dados_cons, 5))
saveRDS(dados_cons, file.path(DIR_TIDY, "_snap_cons_sm.rds"))
