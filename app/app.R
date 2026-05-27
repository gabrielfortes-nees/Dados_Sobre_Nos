# app/app.R
# Dados Sobre Nos · Saude Mental Adolescente · PeNSE 2019-2024 (foco)
# Escopo prototipo: Alagoas em contexto.
#
# Aba 1: 1 indicador -> H × M nas 5 geografias, comparando 2019 → 2024
#        triangulos = Homens, circulos = Mulheres, cor por geografia,
#        linha pontilhada fina conectando os 2 anos.
# Aba 2: Retrato 2024 estilo "barras H × M com linha ref BR-Todos",
#        com checkbox para escolher quais indicadores mostrar.
# Aba 3: Notas.

suppressPackageStartupMessages({
  library(shiny); library(bslib); library(arrow)
  library(dplyr); library(tidyr); library(stringr); library(forcats); library(scales)
  library(ggplot2); library(ggiraph); library(reactable); library(htmltools)
})

# ---- DADOS ----------------------------------------------------------------

arq_parquet <- if (file.exists("../dados_tratados/pense_saude_mental_long.parquet"))
  "../dados_tratados/pense_saude_mental_long.parquet" else
  "dados_tratados/pense_saude_mental_long.parquet"
dados_full <- read_parquet(arq_parquet)

GEO_ESCOPO <- c("Brasil","Alagoas","Maceio")
GEO_LABEL  <- c(Brasil="Brasil", Alagoas="Alagoas", Maceio="Maceió")
GEO_ORDEM  <- c("Brasil","Alagoas","Maceió")
GEO_COR    <- c(Brasil="#374151", Alagoas="#B83260", `Maceió`="#1F6FEB")

# Apenas indicadores que terminam em 2024 (com comparacao real)
INDICADORES <- c(
  sem_amigos           = "Sem amigos próximos",
  preocupado           = "Muito preocupado (30 dias)",
  triste               = "Triste (30 dias)",
  ninguem_preocupava   = "Ninguém se preocupava (30 dias)",
  irritado             = "Irritado, nervoso (30 dias)",
  vida_nao_vale        = "Vida não vale a pena (30 dias)",
  autoaval_sm_negativa = "Autoavaliação SM negativa"
)
INDICADOR_ORDEM <- names(INDICADORES)
INDICADOR_ORDEM_RETRATO <- INDICADOR_ORDEM

DEPS  <- c("Todas"="total", "Pública"="publica", "Privada"="privada")
label_dep <- function(v) names(DEPS)[DEPS == v]

dados <- dados_full %>%
  filter(geo_nome %in% GEO_ESCOPO,
         grupo_idade %in% c("9_ano_ef","13_17"),
         indicador_id %in% INDICADOR_ORDEM) %>%
  mutate(geo_label = GEO_LABEL[geo_nome],
         geo_label = factor(geo_label, levels = GEO_ORDEM),
         indicador_id = factor(indicador_id, levels = INDICADOR_ORDEM),
         indicador_lb = INDICADORES[as.character(indicador_id)])

# ---- TEMA ggplot ----------------------------------------------------------

COR_TEXTO <- "#111827"
COR_MUTED <- "#6B7280"
COR_HOMEM   <- "#1F6FEB"
COR_MULHER  <- "#B83260"
COR_LINHA   <- "#9CA3AF"

tema_base <- function(base = 11) {
  theme_minimal(base_size = base) +
    theme(
      panel.grid.minor   = element_blank(),
      panel.grid.major.x = element_blank(),
      panel.grid.major.y = element_line(color = "#EEF0F3", linewidth = 0.3),
      axis.ticks         = element_blank(),
      axis.text          = element_text(color = COR_MUTED),
      axis.title         = element_text(color = COR_MUTED, size = base - 1),
      strip.text         = element_text(face = "bold", size = base, color = COR_TEXTO, hjust = 0),
      strip.background   = element_blank(),
      legend.position    = "top",
      legend.title       = element_blank(),
      legend.text        = element_text(size = base - 1, color = COR_TEXTO),
      legend.key.height  = unit(0.6, "lines"),
      legend.box         = "horizontal",
      panel.background   = element_rect(fill = "white", color = NA),
      plot.background    = element_rect(fill = "white", color = NA)
    )
}

# ---- CSS extra ------------------------------------------------------------

css_extra <- "
body { font-family: -apple-system, BlinkMacSystemFont, 'Inter', sans-serif; background:#FAFAFB; }
.section-title { font-size: 1.5rem; font-weight: 600; letter-spacing: -0.02em; margin:0 0 4px 0; }
.section-sub { color:#6B7280; margin-bottom: 22px; line-height: 1.5; }
.card-soft { background:#fff; border:1px solid #E5E7EB; border-radius:8px; }
.card-soft .card-body { padding:14px 18px; }
.card-soft .card-head { padding:14px 18px; border-bottom:1px solid #F0F1F4; font-weight:600; }
.filter-card { background:#fff; border:1px solid #E5E7EB; border-radius:8px; padding:18px; position:sticky; top:14px; }
.filter-title { text-transform:uppercase; letter-spacing:0.06em; color:#6B7280; font-size:0.74rem; margin-bottom:14px; font-weight:600; }
.filter-help { color:#6B7280; font-size:0.84rem; line-height:1.5; margin-top:14px; padding-top:14px; border-top:1px solid #F0F1F4; }
.tooltip_ggiraph { background:rgba(17,24,39,0.97) !important; color:#fff !important;
  border-radius:6px !important; padding:9px 12px !important; font-size:0.83rem !important;
  line-height:1.55 !important; box-shadow:0 4px 14px rgba(0,0,0,0.20) !important;
  border:none !important; max-width: 320px; }
.legend-chips { display:flex; flex-wrap:wrap; gap:18px; margin-bottom:10px; font-size:0.88rem; color:#374151; }
.legend-chip { display:inline-flex; align-items:center; gap:6px; }
.legend-dot { width:11px; height:11px; border-radius:50%; display:inline-block; }
.legend-tri { width:0; height:0; border-left:6px solid transparent; border-right:6px solid transparent;
  border-bottom:11px solid; display:inline-block; }
.shape-legend { display:flex; gap:18px; margin-bottom:14px; font-size:0.88rem; color:#374151; }
"

legenda_geo_html <- div(class = "legend-chips",
  lapply(GEO_ORDEM, function(g) {
    tags$span(class = "legend-chip",
      tags$span(class = "legend-dot", style = paste0("background:", GEO_COR[[g]], ";")), g)
  })
)
legenda_sexo_html <- div(class = "shape-legend",
  tags$span(class = "legend-chip",
    tags$span(class = "legend-tri", style = "border-bottom-color:#374151;"),
    "Homens"),
  tags$span(class = "legend-chip",
    tags$span(class = "legend-dot", style = "background:#374151;"),
    "Mulheres"),
  tags$span(class = "legend-chip",
    tags$span(style = "display:inline-block; width:18px; height:0; border-top:1.5px dotted #9CA3AF; vertical-align:middle;"),
    "Conexão 2019 → 2024")
)

# ---- UI Aba 1: COMPARAÇÃO 2019 → 2024 ------------------------------------

ui_compara <- div(style = "padding: 22px 28px;",
  fluidRow(
    column(width = 3,
      div(class = "filter-card",
        div(class = "filter-title", "Filtros"),
        selectInput("c_ind", "Indicador",
                    choices = setNames(INDICADOR_ORDEM, INDICADORES[INDICADOR_ORDEM]),
                    selected = "triste",
                    width = "100%"),
        div(class = "filter-help",
          tags$strong("Comparação 2019 → 2024."), tags$br(),
          "Cada par de pontos mostra a evolução de homens (▲) e mulheres (●) em uma geografia.",
          tags$br(), tags$br(),
          "Cor por geografia. Linha pontilhada conecta os dois anos.",
          tags$br(), tags$br(),
          tags$em("Dep. administrativa:"), " Todas (sem filtro)."))
    ),
    column(width = 9,
      h1(textOutput("c_titulo", inline = TRUE), class = "section-title"),
      p(class = "section-sub", "Trajetória 2019 → 2024 de meninos e meninas em cada geografia. Passe o mouse para ver IC95% e diferença em pontos percentuais."),
      legenda_geo_html,
      legenda_sexo_html,
      div(class = "card-soft", div(class = "card-body",
          girafeOutput("c_plot", height = "520px")))
    )
  )
)

# ---- UI Aba 2: RETRATO 2024 com seletor de variaveis ---------------------

ui_retrato <- div(style = "padding: 22px 28px;",
  fluidRow(
    column(width = 3,
      div(class = "filter-card",
        div(class = "filter-title", "Filtros"),
        radioButtons("r_geo", "Geografia",
          choices = c("Maceió (capital)" = "Maceio",
                      "Alagoas (UF)"     = "Alagoas",
                      "Brasil"           = "Brasil"),
          selected = "Maceio"),
        radioButtons("r_dp", "Dep. administrativa", choices = DEPS, selected = "total"),
        checkboxGroupInput("r_inds", "Indicadores",
          choices  = setNames(INDICADOR_ORDEM_RETRATO, INDICADORES[INDICADOR_ORDEM_RETRATO]),
          selected = INDICADOR_ORDEM_RETRATO),
        uiOutput("r_aviso_desmarcou"),
        div(class = "filter-help",
          tags$strong("Retrato 2024 da geografia."),
          tags$br(),
          "Cada painel: barras Homens × Mulheres da geografia escolhida. ",
          tags$strong("Linha cinza tracejada"),
          " = referência Brasil — Todos para o mesmo indicador.",
          tags$br(), tags$br(),
          "Marque/desmarque indicadores acima para ajustar o painel.",
          tags$br(), tags$br(),
          tags$em("Sem amigos próximos:"), " sem UF específica em 2024 (bug IBGE).") )
    ),
    column(width = 9,
      h1("Retrato 2024 · indicadores por sexo", class = "section-title"),
      p(class = "section-sub", textOutput("r_sub", inline = TRUE)),
      div(class = "shape-legend",
        tags$span(class = "legend-chip",
          tags$span(class = "legend-dot", style = paste0("background:", COR_HOMEM, ";")), "Homens"),
        tags$span(class = "legend-chip",
          tags$span(class = "legend-dot", style = paste0("background:", COR_MULHER, ";")), "Mulheres"),
        tags$span(class = "legend-chip",
          tags$span(style = "display:inline-block; width:18px; height:0; border-top:1.5px dashed #9CA3AF; vertical-align:middle;"),
          "Brasil — Todos")
      ),
      div(class = "card-soft", div(class = "card-body",
          girafeOutput("r_plot", height = "640px")))
    )
  )
)

# ---- UI Aba 3: NOTAS -----------------------------------------------------

ui_notas <- div(style = "padding: 22px 28px; max-width: 820px;",
  h1("Como ler estes dados", class = "section-title"),
  p(class = "section-sub", "Tabelas agregadas da PeNSE/IBGE. Foco em comparação 2019 → 2024."),
  h4("Sobre o recorte 2019 → 2024"),
  p("Os sete indicadores apresentados foram publicados pelo IBGE nas duas ondas mais recentes da PeNSE. ",
    tags$strong("Atenção:"), " a população alvo mudou (2019 = 9° ano EF; 2024 = 13–17 anos). ",
    "Para comparação, o subgrupo 13–15 anos de 2024 é o mais próximo, mas não é equivalência exata."),
  div(style = "padding:14px 18px; background:#FFF7ED; border-left:3px solid #EA580C; border-radius:4px; margin:18px 0;",
    tags$strong("Bug IBGE 2024 sheet 12.1.2. "),
    "Os rótulos de UFs para 'sem amigos próximos' em 2024 estão deslocados. Alagoas (UF) não aparece nesse indicador específico em 2024."),
  h4("Intervalos de confiança"),
  p("Os gráficos mostram apenas a estimativa central. O IC95% aparece no tooltip ao passar o mouse."),
  h4("Fontes"),
  tags$ul(
    tags$li("PeNSE 2019 (Tema 12); PeNSE 2024 (Tema 12); Consolidado longitudinal 2009–2019 (Tema 3 'sem amigos próximos').")
  ),
  tags$p(style = "color:#6B7280; font-size:0.85em;",
    "IBGE. ", tags$em("Pesquisa Nacional de Saúde do Escolar."),
    tags$a(href = "https://www.ibge.gov.br/estatisticas/sociais/saude/9134-pesquisa-nacional-de-saude-do-escolar.html",
           "Portal IBGE", target = "_blank"))
)

ui <- page_navbar(
  title = "Dados Sobre Nós · Saúde Mental Adolescente · PeNSE 2019 → 2024",
  theme = bs_theme(version = 5, bootswatch = "zephyr",
                   bg = "#FAFAFB", fg = "#111827", primary = "#2563EB"),
  header = tags$head(tags$style(HTML(css_extra))),
  nav_panel("Comparação 2019 → 2024", icon = icon("arrow-right"), ui_compara),
  nav_panel("Retrato 2024",            icon = icon("th"),          ui_retrato),
  nav_panel("Notas",                   icon = icon("info-circle"), ui_notas)
)

# ---- SERVER ---------------------------------------------------------------

server <- function(input, output, session) {

  # =============== ABA 1: COMPARACAO 2019 -> 2024 ===============

  output$c_titulo <- renderText({
    req(input$c_ind); INDICADORES[input$c_ind]
  })

  output$c_plot <- renderGirafe({
    req(input$c_ind)
    d <- dados %>%
      filter(indicador_id == input$c_ind,
             ano %in% c(2019, 2024),
             sexo %in% c("homem","mulher"),
             dep_admin == "total") %>%
      mutate(sexo_lb = factor(ifelse(sexo == "homem", "Homens", "Mulheres"),
                              levels = c("Homens","Mulheres")),
             grupo = paste(geo_nome, sexo, sep = "_"))

    if (nrow(d) == 0) {
      return(girafe(ggobj = ggplot() + annotate("text", 1, 1,
        label = "Sem dado para esta combinação", color = "#9CA3AF", size = 4.5) +
        theme_void(), width_svg = 10, height_svg = 4))
    }

    # Tooltip: contar pra cada (geo, sexo) com os 2 anos quando existir
    tt <- d %>%
      arrange(geo_label, sexo, ano) %>%
      group_by(geo_nome, geo_label, sexo, sexo_lb) %>%
      summarise(
        anos_disp = list(ano),
        valores   = list(valor),
        ic_inf_l  = list(ic_inf),
        ic_sup_l  = list(ic_sup),
        .groups = "drop"
      ) %>%
      rowwise() %>%
      mutate(
        delta = if (length(valores) >= 2) valores[[length(valores)]] - valores[[1]] else NA_real_,
        linhas = paste0(
          sapply(seq_along(anos_disp), function(i) {
            sprintf("<tr><td style='padding-right:10px;'>%d</td><td style='text-align:right;'>%.1f%%</td><td style='padding-left:10px;font-size:0.85em;color:#D1D5DB;'>IC: %.1f–%.1f</td></tr>",
                    anos_disp[[i]], valores[[i]], ic_inf_l[[i]], ic_sup_l[[i]])
          }),
          collapse = ""
        ),
        rodape = if (!is.na(delta))
          sprintf("<tr><td colspan='3' style='padding-top:5px;border-top:1px solid #4B5563;font-weight:700;'>Δ %+.1f pp</td></tr>", delta)
        else "",
        tooltip = paste0("<b>", geo_label, " · ", sexo_lb, "</b>",
                         "<table style='margin-top:6px;border-collapse:collapse;'>",
                         linhas, rodape, "</table>")
      ) %>%
      ungroup() %>%
      select(geo_nome, sexo, tooltip)

    d <- d %>% left_join(tt, by = c("geo_nome","sexo"))

    p <- ggplot(d, aes(x = ano, y = valor,
                       color = geo_label,
                       shape = sexo_lb,
                       group = grupo)) +
      geom_line(linetype = "dotted", linewidth = 0.55, alpha = 0.85) +
      geom_point_interactive(aes(tooltip = tooltip,
                                  data_id = paste(geo_nome, sexo, ano)),
                             size = 4, stroke = 1.4) +
      scale_color_manual(values = GEO_COR, drop = FALSE,
                         guide = guide_legend(override.aes = list(linetype = 0, size = 4))) +
      scale_shape_manual(values = c(Homens = 17, Mulheres = 16),
                         guide  = guide_legend(override.aes = list(color = "#374151", linetype = 0, size = 4))) +
      scale_x_continuous(breaks = c(2019, 2024),
                         limits = c(2018.4, 2024.6),
                         expand = c(0, 0)) +
      scale_y_continuous(labels = function(x) paste0(round(x, 0), "%"),
                         limits = c(0, NA),
                         expand = expansion(mult = c(0, 0.08))) +
      labs(x = NULL, y = "% de escolares") +
      tema_base(base = 12) +
      theme(legend.position = "none",
            panel.grid.major.x = element_line(color = "#F4F5F7", linewidth = 0.3))

    girafe(ggobj = p, width_svg = 10, height_svg = 5.6,
           options = list(opts_tooltip(use_fill = TRUE),
                          opts_hover(css = "stroke:#111827; stroke-width:2px;"),
                          opts_hover_inv(css = "opacity:0.20;"),
                          opts_sizing(rescale = TRUE, width = 1),
                          opts_toolbar(saveaspng = FALSE)))
  })

  # =============== ABA 2: RETRATO 2024 com seletor de variaveis ===============

  # Indicadores que tem dado para a geografia 2024 escolhida
  inds_com_dado <- reactive({
    req(input$r_geo)
    dados %>%
      filter(ano == 2024, geo_nome == input$r_geo,
             sexo %in% c("homem","mulher"),
             grupo_idade == "13_17") %>%
      pull(indicador_id) %>% unique() %>% as.character()
  })

  # rastreia quais indicadores foram desmarcados pelo observer (para o aviso)
  inds_removidos <- reactiveVal(character(0))

  observeEvent(input$r_geo, {
    req(input$r_inds)
    disp <- inds_com_dado()
    removidos <- setdiff(input$r_inds, disp)
    inds_removidos(removidos)
    if (length(removidos) > 0) {
      novo_sel <- intersect(input$r_inds, disp)
      updateCheckboxGroupInput(session, "r_inds", selected = novo_sel)
    }
  }, ignoreInit = FALSE)

  output$r_aviso_desmarcou <- renderUI({
    rem <- inds_removidos()
    if (length(rem) == 0) return(NULL)
    div(style = "margin-top:12px; padding:10px 12px; background:#FFF7ED; border-left:3px solid #EA580C; border-radius:4px; font-size:0.82rem; color:#7C2D12;",
      tags$strong("Desmarcado automaticamente:"), tags$br(),
      paste(INDICADORES[rem], collapse = "; "),
      tags$br(), tags$em("Sem dado para esta geografia em 2024.")
    )
  })

  output$r_sub <- renderText({
    req(input$r_geo, input$r_dp)
    sprintf("Geografia: %s · Dep. administrativa: %s · PeNSE 2024, escolares 13–17 anos",
            GEO_LABEL[input$r_geo], label_dep(input$r_dp))
  })

  output$r_plot <- renderGirafe({
    req(input$r_geo, input$r_dp)
    if (is.null(input$r_inds) || length(input$r_inds) == 0) {
      return(girafe(ggobj = ggplot() + annotate("text", 1, 1,
        label = "Selecione ao menos um indicador.", color = "#9CA3AF", size = 4.5) +
        theme_void(), width_svg = 10, height_svg = 4))
    }
    inds_sel <- intersect(input$r_inds, INDICADOR_ORDEM_RETRATO)
    labels_sel <- INDICADORES[inds_sel]

    d <- dados %>%
      filter(ano == 2024, geo_nome == input$r_geo,
             dep_admin == input$r_dp,
             sexo %in% c("homem","mulher"),
             grupo_idade == "13_17",
             indicador_id %in% inds_sel) %>%
      mutate(sexo_lb = factor(ifelse(sexo == "homem","Homens","Mulheres"),
                              levels = c("Homens","Mulheres")),
             indicador_lb = factor(indicador_lb, levels = labels_sel),
             tooltip = sprintf("<b>%s</b><br>%s: %.1f%%<br>IC95%%: [%.2f; %.2f]",
                               indicador_lb, sexo_lb, valor, ic_inf, ic_sup))

    if (nrow(d) == 0) {
      return(girafe(ggobj = ggplot() + annotate("text", 1, 1,
        label = "Sem dado para esta combinação", color = "#9CA3AF", size = 4.5) +
        theme_void(), width_svg = 10, height_svg = 4))
    }

    ref <- dados %>%
      filter(ano == 2024, geo_nome == "Brasil",
             sexo == "total", dep_admin == "total",
             grupo_idade == "13_17",
             indicador_id %in% inds_sel) %>%
      select(indicador_id, indicador_lb, ref_val = valor) %>%
      mutate(indicador_lb = factor(indicador_lb, levels = labels_sel))

    ncol_plot <- if (length(inds_sel) >= 4) 4
                 else if (length(inds_sel) == 3) 3
                 else length(inds_sel)

    p <- ggplot(d, aes(x = sexo_lb, y = valor, fill = sexo_lb)) +
      geom_col_interactive(aes(tooltip = tooltip,
                                data_id = paste(indicador_id, sexo_lb)),
                           width = 0.62) +
      geom_hline(data = ref, aes(yintercept = ref_val),
                 linetype = "dashed", color = COR_LINHA, linewidth = 0.5) +
      geom_text(aes(label = sprintf("%.1f", valor), y = valor),
                vjust = -0.5, size = 3.3, color = COR_TEXTO, fontface = "bold") +
      geom_text(data = ref,
                aes(x = 1.5, y = ref_val, label = sprintf("BR: %.1f", ref_val)),
                inherit.aes = FALSE,
                color = COR_MUTED, size = 2.8, fontface = "italic",
                vjust = -0.6, hjust = 0.5) +
      facet_wrap(~ indicador_lb, ncol = ncol_plot, scales = "free_y") +
      scale_fill_manual(values = c(Homens = COR_HOMEM, Mulheres = COR_MULHER)) +
      scale_y_continuous(labels = function(x) paste0(round(x,0), "%"),
                         limits = c(0, NA),
                         expand = expansion(mult = c(0, 0.20))) +
      labs(x = NULL, y = NULL) +
      tema_base(base = 11) +
      theme(strip.text = element_text(size = 10, lineheight = 1.1, color = COR_TEXTO),
            panel.spacing.x = unit(1.2, "lines"),
            panel.spacing.y = unit(1.6, "lines"),
            legend.position = "none")

    altura <- max(4.0, ceiling(length(inds_sel) / ncol_plot) * 2.6)
    girafe(ggobj = p, width_svg = 12, height_svg = altura,
           options = list(opts_tooltip(use_fill = TRUE),
                          opts_hover(css = "fill-opacity:0.85; stroke:#111827; stroke-width:1px;"),
                          opts_hover_inv(css = "fill-opacity:0.35;"),
                          opts_sizing(rescale = TRUE, width = 1),
                          opts_toolbar(saveaspng = FALSE)))
  })
}

shinyApp(ui, server)
