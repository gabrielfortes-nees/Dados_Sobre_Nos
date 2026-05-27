# _helpers_pense.R
# Funcoes utilitarias para ler tabelas PeNSE com layout padrao 16 colunas:
#   col1 = geografia
#   col2-4   = Total (% / IC inf / IC sup)
#   col5-7   = Homem (% / IC inf / IC sup)
#   col8-10  = Mulher (% / IC inf / IC sup)
#   col11-13 = Publica (% / IC inf / IC sup)
#   col14-16 = Privada (% / IC inf / IC sup)
# Variantes:
#   - 2024 sheets .1 tem marcadores de grupo de idade ("13 a 17 anos", "13 a 15 anos", "16 e 17 anos")
#   - 2012/15/19 nao tem marcadores
#   - 2012 mistura "Total" / "Grandes Regioes" / "Capitais" / "Distrito Federal" como rotulos
#   - 2019 tem so capitais por sheet

ler_pense_layout_padrao <- function(arquivo, sheet,
                                    com_grupo_idade = FALSE,
                                    n_colunas_min = 16,
                                    eh_cv = FALSE) {
  raw <- suppressMessages(read_excel(arquivo, sheet = sheet, col_names = FALSE,
                                     col_types = "text", .name_repair = "minimal"))
  raw <- as.data.frame(raw, stringsAsFactors = FALSE)

  if (ncol(raw) < (if (eh_cv) 11 else n_colunas_min)) {
    stop(sprintf("Sheet '%s' tem %d colunas; esperado >= %d", sheet, ncol(raw),
                 if (eh_cv) 11 else n_colunas_min))
  }

  # Localiza fim do cabecalho
  fim_cabecalho <- NA_integer_
  for (i in seq_len(nrow(raw))) {
    linha_vec <- as.character(unlist(raw[i, ]))
    if (eh_cv) {
      ok <- any(str_detect(replace_na(linha_vec, ""), regex("^\\s*CV\\s*$", TRUE)))
    } else {
      ok <- any(str_detect(replace_na(linha_vec, ""), regex("Limite\\s+superior", TRUE)))
    }
    if (ok) { fim_cabecalho <- i; break }
  }
  if (is.na(fim_cabecalho)) stop(sprintf("Cabecalho nao identificado em '%s'", sheet))

  i0 <- fim_cabecalho + 1
  if (i0 > nrow(raw)) stop("Sem dados apos cabecalho em ", sheet)

  ncols_usar <- if (eh_cv) 11 else 16
  dados <- raw[i0:nrow(raw), 1:ncols_usar, drop = FALSE]
  if (eh_cv) {
    colnames(dados) <- c("geo_nome",
                         "Total_v","Total_cv",
                         "Homem_v","Homem_cv",
                         "Mulher_v","Mulher_cv",
                         "Publica_v","Publica_cv",
                         "Privada_v","Privada_cv")
  } else {
    colnames(dados) <- c("geo_nome",
                         "Total_v","Total_li","Total_ls",
                         "Homem_v","Homem_li","Homem_ls",
                         "Mulher_v","Mulher_li","Mulher_ls",
                         "Publica_v","Publica_li","Publica_ls",
                         "Privada_v","Privada_li","Privada_ls")
  }

  dados <- dados %>%
    filter(!is.na(geo_nome), nzchar(str_squish(geo_nome))) %>%
    filter(!str_detect(geo_nome, regex("^Fonte|^Nota|^Estima", TRUE))) %>%
    # Tira rotulos meramente posicionais que nao sao geografia nem marcador
    filter(!str_detect(geo_nome, regex("^Grandes Regi", TRUE))) %>%
    filter(!str_detect(geo_nome, regex("^Municípios das Capitais$", TRUE))) %>%
    mutate(across(-geo_nome, ~ suppressWarnings(as.numeric(.))))

  # Marcador de grupo de idade (somente sheets .1 da PeNSE 2024)
  if (com_grupo_idade) {
    dados <- dados %>%
      mutate(eh_marcador_idade = str_detect(geo_nome,
                                            regex("^\\s*\\d{2}\\s*[ae]\\s*\\d{2}\\s*anos\\s*$", TRUE)),
             grupo_idade_marcador = if_else(eh_marcador_idade,
                                            str_squish(geo_nome), NA_character_)) %>%
      fill(grupo_idade_marcador, .direction = "down") %>%
      filter(!eh_marcador_idade) %>%
      select(-eh_marcador_idade)
  } else {
    dados <- dados %>% mutate(grupo_idade_marcador = NA_character_)
  }

  # Remove linhas em que nem Total nem Homem nem Mulher tem valor
  dados <- dados %>% filter(!if_all(c(Total_v, Homem_v, Mulher_v), is.na))

  # Pivot longo
  if (eh_cv) {
    long <- dados %>%
      pivot_longer(cols = -c(geo_nome, grupo_idade_marcador),
                   names_to = c("bloco", ".value"), names_sep = "_") %>%
      mutate(
        sexo = case_when(bloco=="Total"~"total", bloco=="Homem"~"homem",
                         bloco=="Mulher"~"mulher", TRUE~"total"),
        dep_admin = case_when(bloco=="Publica"~"publica",
                              bloco=="Privada"~"privada", TRUE~"total")
      ) %>%
      select(geo_nome, grupo_idade_marcador, sexo, dep_admin, cv)
  } else {
    long <- dados %>%
      pivot_longer(cols = -c(geo_nome, grupo_idade_marcador),
                   names_to = c("bloco", ".value"), names_sep = "_") %>%
      rename(valor = v, ic_inf = li, ic_sup = ls) %>%
      mutate(
        sexo = case_when(bloco=="Total"~"total", bloco=="Homem"~"homem",
                         bloco=="Mulher"~"mulher", TRUE~"total"),
        dep_admin = case_when(bloco=="Publica"~"publica",
                              bloco=="Privada"~"privada", TRUE~"total")
      ) %>%
      select(geo_nome, grupo_idade_marcador, sexo, dep_admin, valor, ic_inf, ic_sup)
  }
  long
}

# Inferencia automatica do nivel geografico de uma linha pelo nome
# Compara com listas: capitais conhecidas, UFs, regioes
classificar_geo <- function(nomes, dica_raw = NULL) {
  # 'dica_raw' eh um vetor mesmo tamanho de 'nomes', informando de que sheet
  # a linha veio: "regiao", "uf", "capital", "uf_regiao", "misto" ou NA.
  # Quando o nome eh ambiguo (Rio de Janeiro, Sao Paulo) usamos a dica.
  if (!exists("UF_LISTA", inherits = TRUE)) stop("UF_LISTA ausente; source 00_setup.R primeiro")

  capitais_canon <- normalizar_geo(UF_LISTA$capital_nome)
  ufs_canon      <- normalizar_geo(UF_LISTA$uf_nome)
  regioes_canon  <- normalizar_geo(unique(UF_LISTA$regiao))
  nomes_norm     <- normalizar_geo(nomes)

  if (is.null(dica_raw)) dica_raw <- rep(NA_character_, length(nomes))

  out_nivel  <- character(length(nomes))
  out_codigo <- character(length(nomes))
  out_nome   <- character(length(nomes))

  for (i in seq_along(nomes)) {
    nm   <- nomes_norm[i]
    dica <- dica_raw[i]

    if (str_detect(nm, regex("^Brasil$", TRUE))) {
      out_nivel[i]  <- "brasil";   out_codigo[i] <- "BR"; out_nome[i] <- "Brasil"
    } else if (str_detect(nm, regex("^Total( das Capitais)?$", TRUE))) {
      out_nivel[i]  <- "total_capitais"; out_codigo[i] <- "TOTAL_CAP"; out_nome[i] <- "Total das Capitais"
    } else if (nm %in% regioes_canon) {
      out_nivel[i]  <- "regiao"; out_codigo[i] <- nm; out_nome[i] <- nm
    } else {
      # Ambiguidade: nome esta em UFs E em capitais (RJ, SP)
      eh_uf  <- nm %in% ufs_canon
      eh_cap <- nm %in% capitais_canon
      if (eh_uf && eh_cap) {
        # Usa a dica da sheet de origem
        if (!is.na(dica) && dica == "capital") {
          idx <- match(nm, capitais_canon)
          out_nivel[i]  <- "capital"
          out_codigo[i] <- paste0("CAP-", UF_LISTA$uf_codigo[idx])
          out_nome[i]   <- UF_LISTA$capital_nome[idx]
        } else {
          # Default: uf (sheets .2 e consolidado_uf)
          idx <- match(nm, ufs_canon)
          out_nivel[i]  <- "uf"
          out_codigo[i] <- UF_LISTA$uf_codigo[idx]
          out_nome[i]   <- UF_LISTA$uf_nome[idx]
        }
      } else if (eh_uf) {
        idx <- match(nm, ufs_canon)
        out_nivel[i]  <- "uf"; out_codigo[i] <- UF_LISTA$uf_codigo[idx]; out_nome[i] <- UF_LISTA$uf_nome[idx]
      } else if (eh_cap) {
        idx <- match(nm, capitais_canon)
        out_nivel[i]  <- "capital"
        out_codigo[i] <- paste0("CAP-", UF_LISTA$uf_codigo[idx])
        out_nome[i]   <- UF_LISTA$capital_nome[idx]
      } else {
        out_nivel[i]  <- "outro"; out_codigo[i] <- NA_character_; out_nome[i] <- nomes[i]
      }
    }
  }
  list(nivel = out_nivel, codigo = out_codigo, nome = out_nome)
}
