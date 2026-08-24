# Figure PDP SHAP values

# Libraries ----
library(shapviz)
library(ggplot2)
library(dplyr)


# Load data ----

srq_env <- new.env()
load("sessions/main4_srq_shap.RData", envir = srq_env)


srqlongit_env <- new.env()
load("sessions/main4_srqlongit_shap.RData", envir = srqlongit_env)

# Custom function ----

change_plot <- function(p){
  p + theme_bw() + theme(axis.text.x = element_text(angle = 45, vjust = 1, hjust = 1)) +  
    theme(
      panel.background = element_blank(),    # Remove panel background
      panel.grid.major = element_blank(),    # Remove major grid lines
      panel.grid.minor = element_blank(),    # Remove minor grid lines
      plot.background = element_blank() ,
      legend.position = "top"# Remove plot background
    ) + geom_hline(yintercept = 0, linetype = "dashed", color = "darkgrey")
}

# Changing categories ----

prepareData <- function(dt) {
  
  safe_recode <- function(data, var, ...) {
    if (var %in% names(data)) {
      data[[var]] <- forcats::fct_recode(data[[var]], ...)
    }
    return(data)
  }
  
  
  dt <- safe_recode(dt, "Sexo", "Female" = "Feminino", "Male" = "Masculino")
  dt <- safe_recode(dt, "Ocupacao", "Unemployed" = "Desempregado (a)", "Sickness benefit" = "Aposentado ou em auxílio-doença", "Student" = "Estudante", "Wage earner" = "Trabalhador(a) assalariado(a)", "Self-employed worker" = "Trabalhador(a) autônomo")
  dt <- safe_recode(dt, "Educacao", "Incomplete primary " = "Não terminei o ensino fundamental", "Primary" = "Ensino Fundamental", "Secondary" = "Ensino Médio", "Undergraduate (college)" = "Graduação (faculdade)", "Postgraduate" = "Pós-graduação (especialização, mestrado, doutorado)")
  dt <- safe_recode(dt, "Estado_civil", "Single" = "Solteiro(a)", "Separated" = "Separado(a)", "Married (or living together with someone)" = "Casado(a) (ou mora junto com alguém)", "Widowed" = "Viúvo(a)")
  dt <- safe_recode(dt, "Renda", "Less than R$2,004" = "Menor que R$2.004", "Between R$2,005 and R$8,641" = "Entre R$2.005 e R$8.640", "More than R$8,641" = "Maior que R$ 8.641")
  dt <- safe_recode(dt, "Teste_covid19_recat", "Yes" = "1", "No or don't know" = "0")
  dt <- safe_recode(dt, "Atividade_fisica", "Yes" = "1", "No" = "0")
  dt <- safe_recode(dt, "wave", "Wave 1" = "No", "Wave 2" = "Yes")
  dt <- safe_recode(dt, "Numero_pessoas", "Lives alone" = "Moro sozinho (a)", "2 people" = "2 pessoas", "3 people" = "3 pessoas", "4 or more people" = "4 ou mais pessoas")
  dt <- safe_recode(dt, "n_disorders", "None" = "0", "1" = "1", "2 or more" = "2_or_more")
  dt <- safe_recode(dt, "Mudanca_renda", "Yes" = "1", "No" = "0")
  dt <- safe_recode(dt, "Consegue_distrair", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "Tratamento_psiquiatrico", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "Tratamento_psiquiatrico_passado", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "Medicacao", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "Medicacao_passado", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "Medicacao_mudanca", "Yes" = "Sim", "No" = "Não")
  dt <- safe_recode(dt, "which_disorders_recoded", "None" = "Nenhum", "Only Anxiety Disorders" = "Anxiety_disorders_only", "Only Depressive Disorders" = "Depressive_disorders_only", "Depression and Anxiety" = "Depressive_and_anxiety", "Anxiety, Depressive and Others" = "Anxiety_Depressive_Others")
  
  return(dt)
}

srq_env$X <- prepareData(srq_env$X)
srqlongit_env$X <- prepareData(srqlongit_env$X)


# New vars names ----
 
cross_vars_names <- c(
  "Age",
  "Sex",
  "Occupation",
  "Marital_status",
  "Number_people",
  "Education",
  "Income",
  "Income_change",
  "Hobbies",
  "Alcohol",
  "Alcohol_increase",
  "Physical_activity",
  "Covid19_news",
  "Psychiatric_treatment",
  "Past_psychiatric_treatment",
  "Medication",
  "Past_medication",
  "Medication_change",
  "Covid19_test",
  "Home_office",
  "Vacation",
  "Number_disorders",
  "Which_disorders",
  "Wave_2"
)

#[1] "Idade"                   "Ocupacao"                "Estado_civil"            "Educacao"                "Renda"                  
#[6] "Alcool"                  "Atividade_fisica"        "Noticias_covid19"        "which_disorders_recoded" "srq_bin"                
#[11] "outcome"    

longit_vars_names <- c(
  "Age",
  "Occupation",
  "Marital_status",
  "Education",
  "Income",
  "Alcohol",
  "Physical_activity",
  "Covid19_news",
  "Which_disorders",
  "CMD_wave_1",
  "Outcome"
)


colnames(srq_env$X) <- cross_vars_names
colnames(srq_env$shap) <- cross_vars_names

colnames(srqlongit_env$X) <- longit_vars_names
colnames(srqlongit_env$shap) <- longit_vars_names

traj <- factor(paste0(srqlongit_env$X$CMD_wave_1, srqlongit_env$X$Outcome))
traj

Trajectory <- forcats::fct_recode(traj, "Absent" = "NoNo", "Incident" = "NoYes", "Remitent" = "YesNo", "Persistent" = "YesYes")

srqlongit_env$X$Trajectory <- Trajectory
srqlongit_env$shap <- cbind(srqlongit_env$shap, Trajectory = 0)

# Relevel ----
srqlongit_env$X$Income <- relevel(srqlongit_env$X$Income, ref = "Less than R$2,004")
srq_env$X$Income <- relevel(srq_env$X$Income, ref = "Less than R$2,004")


# SHAP dependence plots

srq_shv <- shapviz(srq_env$shap, X = srq_env$X)
srqlongit_shv <- shapviz(srqlongit_env$shap, X = srqlongit_env$X)

color_var_param <- "Trajectory"

## Age

cross_age_sdplot <- sv_dependence(srq_shv, v = "Age", color_var = "Age", alpha = 0.5, color = "darkgrey")
cross_age_sdplot <- cross_age_sdplot + geom_smooth(method = "loess", se = FALSE, color = "orange", size = 1.5)
cross_age_sdplot


longit_age_sdplot <- sv_dependence(srqlongit_shv, v = "Age", color_var = "Age", viridis_args = list(option = "cividis"), alpha = 0.5, color = "darkgrey")
longit_age_sdplot <- longit_age_sdplot + geom_smooth(method = "loess", se = FALSE, color = "orange", size = 1.5)
longit_age_sdplot



# Which_disorders ----

cross_disorders_sdplot <- sv_dependence(
  srq_shv,
  v = "Which_disorders",
  color_var = "Which_disorders",
  viridis_args = list(option = "viridis"),
  color = "darkgrey",
  alpha = 0.5
)

longit_disorders_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Which_disorders",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)



# Educacao ----

cross_education_sdplot <- sv_dependence(
  srq_shv,
  v = "Education",
  color_var = "Education",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)

longit_education_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Education",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)

# Renda ----

cross_income_sdplot <- sv_dependence(
  srq_shv,
  v = "Income",
  color_var = "Income",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)
longit_income_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Income",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)

# Ocupacao ----

cross_occupation_sdplot <- sv_dependence(
  srq_shv,
  v = "Occupation",
  color_var = "Occupation",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)
longit_occupation_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Occupation",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)


# Alcohol ----

cross_alcool_sdplot <- sv_dependence(
  srq_shv,
  v = "Alcohol_increase",
  color_var = "Alcohol_increase",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
) 


longit_alcool_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Alcohol",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)

cross_alcool_sdplot
longit_alcool_sdplot


# Atividade_fisica ----

cross_physical_sdplot <- sv_dependence(
  srq_shv,
  v = "Physical_activity",
  color_var = "Physical_activity",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)

longit_physical_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Physical_activity",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)

# Noticias_covid19 ----

cross_news_sdplot <- sv_dependence(
  srq_shv,
  v = "Covid19_news",
  color_var = "Covid19_news",
  viridis_args = list(option = "cividis"),
  color = "darkgrey",
  alpha = 0.5
)
longit_news_sdplot <- sv_dependence(
  srqlongit_shv,
  v = "Covid19_news",
  color_var = color_var_param,
  viridis_args = list(option = "cividis"),
  alpha = 0.5
)


# Panel ---- 

get_legend <- function(my_plot) {
  plot_grob <- ggplotGrob(my_plot)
  legend <- gtable::gtable_filter(plot_grob, "guide-box")
  return(legend)
}

# Extract the legend
legend <- get_legend(longit_education_sdplot + theme(legend.position = "top"))

# 800 x 700
gridExtra::grid.arrange(
 
  cross_age_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none") ,
  longit_age_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_education_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_education_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_income_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_income_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_occupation_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_occupation_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  legend,
  ncol = 4,
  heights = c(1, 1, 0.2)
)

gridExtra::grid.arrange(
  cross_disorders_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_disorders_sdplot %>% change_plot + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_alcool_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_alcool_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_physical_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_physical_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  cross_news_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Classification") + theme(legend.position = "none"),
  longit_news_sdplot %>% change_plot() + ggtitle("", subtitle = "CMD Prediction") + theme(legend.position = "none"),
  legend,
  ncol = 4,
  heights = c(1, 1, 0.2)
)

# SHAP variable importance ----

sv_importance(srq_shv, show_numbers = TRUE, fill = "darkgray") %>% change_plot()


srqlongit_shv$X <- srqlongit_shv$X %>% select(-Outcome, -Trajectory)
srqlongit_shv$S <- srqlongit_shv$S[, which(!colnames(srqlongit_shv$S) %in% c("Outcome", "Trajectory"))]

sv_importance(srqlongit_shv, show_numbers = TRUE) %>% change_plot()

gridExtra::grid.arrange(
  sv_importance(srq_shv, show_numbers = TRUE, fill = "darkgray") %>% change_plot() + ggtitle("CMD Classification"),
  sv_importance(srqlongit_shv, show_numbers = TRUE) %>% change_plot() + ggtitle("CMD Prediction"),
  ncol = 2
)




# Variables exclusive of cross-sectional model
# Consegue_distrair ----

cross_distracao_sdplot <- sv_dependence(
  srq_shv,
  v = "Consegue_distrair",
  color_var =  "Consegue_distrair",
  viridis_args = list(option = "viridis"),
  alpha = 0.5
)



#---------------------------------
# END
#--------------------------------

