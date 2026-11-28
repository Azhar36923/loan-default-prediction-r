# =============================================================================
# Predicting Loan Default with Logistic Regression, Decision Trees,
# Random Forests, and SMOTE  (version that SAVES plots and results)
#
# Author : Azharul Islam
# Course : DSCI-724 Data Mining for Managers, University of South Dakota
# Data   : Default_Fin.csv (Kaggle, synthetic loan-default data)
#          https://www.kaggle.com/datasets/kmldas/loan-default-prediction
#
# How to run:
#   1. Put Default_Fin.csv in:  C:/Users/islam/Downloads/Project 1
#   2. Open this file in RStudio and click "Source" (or select all + Run).
#   3. When it finishes you will have:
#        C:/Users/islam/Downloads/Project 1/plots/    -> every chart as a .png
#        C:/Users/islam/Downloads/Project 1/results/  -> Loan_Default_Results.xlsx
# =============================================================================

# ---- 0. Settings: folder locations ------------------------------------------
# R uses forward slashes "/" in Windows paths.
base_dir    <- "C:/Users/islam/Downloads/Project 1"
plot_dir    <- file.path(base_dir, "plots")
results_dir <- file.path(base_dir, "results")

# Create the folders if they don't exist yet
dir.create(plot_dir,    showWarnings = FALSE, recursive = TRUE)
dir.create(results_dir, showWarnings = FALSE, recursive = TRUE)

# ---- 1. Packages ------------------------------------------------------------
# Run this install line ONCE (remove the # at the start), then add the # back.
# install.packages(c("caret", "corrplot", "ggplot2", "pROC", "rpart",
#                    "rpart.plot", "randomForest", "smotefamily", "car", "writexl"))
library(caret)
library(corrplot)
library(ggplot2)
library(pROC)
library(rpart)
library(rpart.plot)
library(randomForest)
library(smotefamily)
library(car)
library(writexl)

# ---- 2. Helper functions ----------------------------------------------------
# save_plot(): call it right AFTER drawing a chart. The chart stays in the
# RStudio Plots pane and a copy is saved as a .png in the plots folder.
save_plot <- function(file_name, width = 1000, height = 700) {
  dev.copy(png, filename = file.path(plot_dir, paste0(file_name, ".png")),
           width = width, height = height, res = 120)
  dev.off()
  cat("Saved plot:", file_name, ".png\n")
}

# to_sheet(): turns a table/matrix into a data frame with the row names
# as the first column, so it looks right in Excel.
to_sheet <- function(x, first_col = "Item") {
  d <- as.data.frame.matrix(as.matrix(x))
  d <- cbind(rownames(d), d)
  names(d)[1] <- first_col
  rownames(d) <- NULL
  d
}

# get_metrics(): accuracy, precision, recall, F1 from a Predicted x Actual table
get_metrics <- function(cm) {
  TN <- cm["No", "No"];  FN <- cm["No", "Yes"]
  FP <- cm["Yes", "No"]; TP <- cm["Yes", "Yes"]
  accuracy  <- (TP + TN) / sum(cm)
  precision <- TP / (TP + FP)
  recall    <- TP / (TP + FN)
  f1        <- 2 * precision * recall / (precision + recall)
  c(Accuracy = accuracy, Precision = precision, Recall = recall, F1 = f1)
}

# Everything that goes to Excel is collected in this list (one item = one sheet)
excel_sheets <- list()

# ---- 3. Load data -----------------------------------------------------------
Default_Fin <- read.csv(file.path(base_dir, "Default_Fin.csv"))

str(Default_Fin)                 # 10,000 obs. of 5 variables
head(Default_Fin)
dim(Default_Fin)
summary(Default_Fin)
colSums(is.na(Default_Fin))      # no missing values

# Remove the Index column (row identifier, not a predictor)
Default_Fin <- Default_Fin[, -1]

# ---- 4. Exploratory data analysis -------------------------------------------
cont_vars <- c("Bank.Balance", "Annual.Salary")

# 4.1 Boxplots
par(mfrow = c(1, 3))
boxplot(Default_Fin$Bank.Balance,  main = "Boxplot of Bank Balance",      col = "skyblue")
boxplot(Default_Fin$Annual.Salary, main = "Boxplot of Annual Salary",     col = "lightgreen")
boxplot(Default_Fin$Employed,      main = "Boxplot of Employment Status", col = "lightcoral")
save_plot("01_boxplots", width = 1400, height = 600)
par(mfrow = c(1, 1))

# 4.2 Tukey five-number summaries
five_num_table <- sapply(Default_Fin[cont_vars],
                         function(x) quantile(x, probs = c(0, 0.25, 0.5, 0.75, 1)))
five_num_table
excel_sheets[["Five_Number_Summary"]] <- to_sheet(five_num_table, "Percentile")

# 4.3 Descriptive statistics for continuous variables
descriptive_stats <- data.frame(
  Variable = cont_vars,
  Min    = sapply(Default_Fin[cont_vars], min),
  Q1     = sapply(Default_Fin[cont_vars], function(x) quantile(x, 0.25)),
  Median = sapply(Default_Fin[cont_vars], median),
  Mean   = sapply(Default_Fin[cont_vars], mean),
  Q3     = sapply(Default_Fin[cont_vars], function(x) quantile(x, 0.75)),
  Max    = sapply(Default_Fin[cont_vars], max),
  SD     = sapply(Default_Fin[cont_vars], sd)
)
print(descriptive_stats)
excel_sheets[["Descriptive_Stats"]] <- descriptive_stats

# 4.4 Frequency counts for categorical variables
freq_employed  <- table(Default_Fin$Employed)
freq_defaulted <- table(Default_Fin$Defaulted.)
freq_employed; freq_defaulted
excel_sheets[["Frequency_Counts"]] <- data.frame(
  Variable = c(rep("Employed", 2), rep("Defaulted", 2)),
  Value    = c(names(freq_employed), names(freq_defaulted)),
  Count    = c(as.numeric(freq_employed), as.numeric(freq_defaulted)),
  Percent  = round(c(prop.table(freq_employed), prop.table(freq_defaulted)) * 100, 2)
)

# 4.5 Pearson correlation matrix and heatmap
cor_matrix <- cor(Default_Fin, method = "pearson")
round(cor_matrix, 3)
excel_sheets[["Correlation_Matrix"]] <- to_sheet(round(cor_matrix, 4), "Variable")

corrplot(cor_matrix, method = "color", type = "upper",
         addCoef.col = "black", tl.col = "black", tl.srt = 45, number.cex = 0.9,
         col = colorRampPalette(c("green", "white", "blue"))(200))
save_plot("02_correlation_heatmap", width = 900, height = 900)

# ---- 5. Data preparation ----------------------------------------------------
Default_Fin$EmployedFac  <- factor(Default_Fin$Employed,   levels = c(0, 1),
                                   labels = c("Unemployed", "Employed"))
Default_Fin$DefaultedFac <- factor(Default_Fin$Defaulted., levels = c(0, 1),
                                   labels = c("No", "Yes"))

# Stratified 70/30 train/test split
set.seed(123)
train_index <- createDataPartition(y = Default_Fin$DefaultedFac, p = 0.70, list = FALSE)
train_data <- Default_Fin[train_index, ]
test_data  <- Default_Fin[-train_index, ]

excel_sheets[["Train_Test_Split"]] <- data.frame(
  Dataset      = c("Training set", "Test set"),
  Observations = c(nrow(train_data), nrow(test_data)),
  Pct_Default  = round(c(mean(train_data$DefaultedFac == "Yes"),
                         mean(test_data$DefaultedFac  == "Yes")) * 100, 2)
)

true_class   <- test_data$DefaultedFac
test_numeric <- ifelse(true_class == "Yes", 1, 0)

# ---- 6. Model 1: Logistic regression (baseline) ----------------------------
logit_model <- glm(Defaulted. ~ Employed + Bank.Balance + Annual.Salary,
                   data = train_data, family = binomial)
summary(logit_model)

excel_sheets[["Logit_Coefficients"]] <- to_sheet(coef(summary(logit_model)), "Term")
excel_sheets[["Logit_Fit_Stats"]] <- data.frame(
  Statistic = c("Null Deviance", "Residual Deviance", "AIC", "Fisher Scoring Iterations"),
  Value     = c(logit_model$null.deviance, logit_model$deviance,
                logit_model$aic, logit_model$iter)
)

# Multicollinearity check (VIF)
vif_values <- vif(logit_model)
vif_values
excel_sheets[["VIF"]] <- data.frame(Predictor = names(vif_values), VIF = as.numeric(vif_values))

logit_prob <- predict(logit_model, newdata = test_data, type = "response")
logit_pred <- factor(ifelse(logit_prob >= 0.5, "Yes", "No"), levels = c("No", "Yes"))
cm_logit   <- table(Predicted = logit_pred, Actual = true_class)

cm_logit_caret <- confusionMatrix(data = logit_pred, reference = true_class, positive = "Yes")
cm_logit_caret

# Confusion matrix heatmap (ggplot is saved with ggsave)
cm_data <- as.data.frame(cm_logit_caret$table)
p_cm_logit <- ggplot(cm_data, aes(Prediction, Reference, fill = Freq)) +
  geom_tile() +
  geom_text(aes(label = Freq), color = "white", size = 6) +
  scale_fill_gradient(low = "blue", high = "red") +
  ggtitle("Confusion Matrix Heatmap - Logistic Regression") +
  theme_minimal()
print(p_cm_logit)
ggsave(file.path(plot_dir, "03_confusion_matrix_logistic.png"), p_cm_logit,
       width = 7, height = 5, dpi = 150)

roc_logit <- roc(response = test_numeric, predictor = logit_prob)
auc(roc_logit)
plot(roc_logit, col = "blue", lwd = 3, main = "ROC Curve - Logistic Regression")
abline(a = 0, b = 1, lty = 2, col = "gray")
save_plot("04_roc_logistic")

# Diagnostic plots
par(mfrow = c(2, 2))
plot(logit_model)
save_plot("05_logistic_diagnostics", width = 1200, height = 1000)
par(mfrow = c(1, 1))

# ---- 7. Model 2: Decision tree ---------------------------------------------
tree_model <- rpart(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                    data = train_data, method = "class")

rpart.plot(tree_model, type = 2, extra = 104, fallen.leaves = TRUE,
           main = "Decision Tree for Loan Default")
save_plot("06_decision_tree", width = 1200, height = 800)

tree_pred <- predict(tree_model, newdata = test_data, type = "class")
tree_prob <- predict(tree_model, newdata = test_data, type = "prob")[, "Yes"]
cm_tree   <- table(Predicted = tree_pred, Actual = true_class)
cm_tree

roc_tree <- roc(response = test_numeric, predictor = tree_prob)
auc(roc_tree)
plot(roc_tree, col = "darkgreen", lwd = 3, main = "ROC Curve - Decision Tree")
abline(a = 0, b = 1, lty = 2, col = "gray")
save_plot("07_roc_decision_tree")

# ---- 8. Model 3: Random forest (baseline) ----------------------------------
set.seed(123)
rf_model <- randomForest(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                         data = train_data, ntree = 500, mtry = 2, importance = TRUE)
rf_model
excel_sheets[["RF_OOB_Confusion"]] <- to_sheet(rf_model$confusion, "Actual")

varImpPlot(rf_model, main = "Random Forest Variable Importance")
save_plot("08_variable_importance_rf", width = 1200, height = 600)
excel_sheets[["RF_Importance"]] <- to_sheet(importance(rf_model), "Predictor")

rf_pred <- predict(rf_model, newdata = test_data)
rf_prob <- predict(rf_model, newdata = test_data, type = "prob")[, "Yes"]
cm_rf   <- table(Predicted = rf_pred, Actual = true_class)
cm_rf

roc_rf <- roc(response = test_numeric, predictor = rf_prob)
auc(roc_rf)
plot(roc_rf, col = "purple", lwd = 3, main = "ROC Curve - Random Forest")
abline(a = 0, b = 1, lty = 2, col = "gray")
save_plot("09_roc_random_forest")

# ---- 9. Hyperparameter tuning (10-fold cross-validation) --------------------
train_control <- trainControl(method = "cv", number = 10,
                              classProbs = TRUE, summaryFunction = twoClassSummary)

# 9.1 Decision tree: maxdepth
set.seed(123)
dt_depth_cv <- train(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                     data = train_data, method = "rpart2",
                     trControl = train_control,
                     tuneGrid = expand.grid(maxdepth = c(2, 4, 6, 8, 10)),
                     metric = "ROC")
dt_depth_cv
excel_sheets[["CV_Tree_Depth"]] <- dt_depth_cv$results

# 9.2 Decision tree: minsplit (caret chooses cp)
minsplit_values <- c(5, 10, 20, 30, 50)
dt_minsplit_results <- data.frame()
set.seed(123)
for (ms in minsplit_values) {
  dt_ms_model <- train(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                       data = train_data, method = "rpart",
                       trControl = train_control, tuneLength = 5, metric = "ROC",
                       control = rpart.control(minsplit = ms))
  best_row <- dt_ms_model$results[which.max(dt_ms_model$results$ROC), ]
  dt_minsplit_results <- rbind(dt_minsplit_results,
                               data.frame(minsplit = ms, cp = best_row$cp, ROC = best_row$ROC))
}
dt_minsplit_results
excel_sheets[["CV_Tree_Minsplit"]] <- dt_minsplit_results

# 9.3 Refit tuned tree and evaluate
final_tree <- rpart(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                    data = train_data, method = "class",
                    control = rpart.control(maxdepth = dt_depth_cv$bestTune$maxdepth))
cm_tree_cv <- table(Predicted = predict(final_tree, newdata = test_data, type = "class"),
                    Actual = true_class)
cm_tree_cv

# 9.4 Random forest: mtry
set.seed(123)
rf_cv_model <- train(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                     data = train_data, method = "rf",
                     trControl = train_control, tuneGrid = expand.grid(mtry = c(1, 2, 3)),
                     ntree = 500, metric = "ROC")
rf_cv_model
excel_sheets[["CV_RF_mtry"]] <- rf_cv_model$results

set.seed(123)
final_rf <- randomForest(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                         data = train_data, ntree = 500,
                         mtry = rf_cv_model$bestTune$mtry, importance = TRUE)
cm_rf_cv <- table(Predicted = predict(final_rf, newdata = test_data), Actual = true_class)
cm_rf_cv

# ---- 10. Model 4: Random forest trained on SMOTE-balanced data -------------
X_train <- train_data[, c("Employed", "Bank.Balance", "Annual.Salary")]
y_train <- ifelse(train_data$DefaultedFac == "Yes", 1, 0)

set.seed(123)
smote_output <- SMOTE(X = X_train, target = y_train, K = 5, dup_size = 5)
train_smote  <- smote_output$data
train_smote$DefaultedFac <- factor(ifelse(train_smote$class == 1, "Yes", "No"),
                                   levels = c("No", "Yes"))
table(train_smote$DefaultedFac)

excel_sheets[["SMOTE_Class_Balance"]] <- data.frame(
  Dataset = c("Original training set", "SMOTE training set"),
  No      = c(sum(train_data$DefaultedFac == "No"),  sum(train_smote$DefaultedFac == "No")),
  Yes     = c(sum(train_data$DefaultedFac == "Yes"), sum(train_smote$DefaultedFac == "Yes")),
  Pct_Yes = round(c(mean(train_data$DefaultedFac == "Yes"),
                    mean(train_smote$DefaultedFac == "Yes")) * 100, 2)
)

set.seed(123)
rf_smote_model <- randomForest(DefaultedFac ~ Employed + Bank.Balance + Annual.Salary,
                               data = train_smote, ntree = 500, mtry = 2, importance = TRUE)
rf_smote_model
excel_sheets[["RF_SMOTE_OOB_Confusion"]] <- to_sheet(rf_smote_model$confusion, "Actual")

# Evaluate on the ORIGINAL (unbalanced) test set
rf_smote_pred <- predict(rf_smote_model, newdata = test_data)
rf_smote_prob <- predict(rf_smote_model, newdata = test_data, type = "prob")[, "Yes"]
cm_rf_smote   <- table(Predicted = rf_smote_pred, Actual = true_class)
cm_rf_smote

p_cm_smote <- ggplot(as.data.frame(cm_rf_smote), aes(Predicted, Actual, fill = Freq)) +
  geom_tile() +
  geom_text(aes(label = Freq), color = "white", size = 6) +
  scale_fill_gradient(low = "blue", high = "red") +
  ggtitle("Confusion Matrix Heatmap - Random Forest with SMOTE") +
  theme_minimal()
print(p_cm_smote)
ggsave(file.path(plot_dir, "10_confusion_matrix_rf_smote.png"), p_cm_smote,
       width = 7, height = 5, dpi = 150)

roc_rf_smote <- roc(response = test_numeric, predictor = rf_smote_prob)
auc(roc_rf_smote)

# ---- 11. Model comparison ---------------------------------------------------
# Test-set confusion matrices, all in one sheet
all_cms <- list(Logistic_Regression = cm_logit, Decision_Tree = cm_tree,
                Tuned_Decision_Tree = cm_tree_cv, Random_Forest = cm_rf,
                Tuned_Random_Forest = cm_rf_cv, RF_with_SMOTE = cm_rf_smote)
excel_sheets[["Confusion_Matrices"]] <- do.call(rbind, lapply(names(all_cms), function(m) {
  cm <- all_cms[[m]]
  data.frame(Model = m,
             TN = cm["No", "No"], FP = cm["Yes", "No"],
             FN = cm["No", "Yes"], TP = cm["Yes", "Yes"])
}))

model_metrics <- rbind(
  Logistic_Regression = get_metrics(cm_logit),
  Decision_Tree       = get_metrics(cm_tree),
  Random_Forest       = get_metrics(cm_rf),
  RF_with_SMOTE       = get_metrics(cm_rf_smote)
)
model_metrics <- cbind(model_metrics,
                       AUC = c(auc(roc_logit), auc(roc_tree), auc(roc_rf), auc(roc_rf_smote)))
round(model_metrics, 4)
excel_sheets[["Model_Comparison"]] <- to_sheet(round(model_metrics, 4), "Model")

# ROC curves for all models
plot(roc_logit, col = "blue", lwd = 2, main = "ROC Curve Comparison")
lines(roc_tree,     col = "darkgreen", lwd = 2)
lines(roc_rf,       col = "purple",    lwd = 2)
lines(roc_rf_smote, col = "red",       lwd = 2)
abline(a = 0, b = 1, lty = 2, col = "gray")
legend("bottomright",
       legend = c(paste("Logistic (AUC =",   round(auc(roc_logit), 3), ")"),
                  paste("Tree (AUC =",       round(auc(roc_tree), 3), ")"),
                  paste("RF (AUC =",         round(auc(roc_rf), 3), ")"),
                  paste("RF + SMOTE (AUC =", round(auc(roc_rf_smote), 3), ")")),
       col = c("blue", "darkgreen", "purple", "red"), lwd = 2)
save_plot("11_roc_comparison")

# ---- 12. Interpreting the selected model ------------------------------------
importance(rf_smote_model)
excel_sheets[["RF_SMOTE_Importance"]] <- to_sheet(importance(rf_smote_model), "Predictor")

varImpPlot(rf_smote_model, main = "Variable Importance - SMOTE Random Forest Model",
           col = "darkblue")
save_plot("12_variable_importance_rf_smote", width = 1200, height = 600)

partialPlot(rf_smote_model, pred.data = train_smote, x.var = "Bank.Balance",
            main = "Effect of Bank Balance on Default Probability")
save_plot("13_partial_dependence_bank_balance")

# Save the selected model
saveRDS(rf_smote_model, file = file.path(results_dir, "best_model_rf_smote.rds"))

# Example: score two hypothetical new applicants
new_customers <- data.frame(
  Employed      = c(1, 0),
  Bank.Balance  = c(12000, 2000),
  Annual.Salary = c(450000, 120000)
)
new_results <- cbind(new_customers,
                     Predicted_Class = predict(rf_smote_model, newdata = new_customers),
                     Prob_Default    = round(predict(rf_smote_model, newdata = new_customers,
                                                     type = "prob")[, "Yes"], 3))
new_results
excel_sheets[["New_Customer_Predictions"]] <- new_results

# ---- 13. Write all results to Excel -----------------------------------------
excel_file <- file.path(results_dir, "Loan_Default_Results.xlsx")
write_xlsx(excel_sheets, path = excel_file)

cat("\nDone!\n")
cat("Plots saved in:  ", plot_dir, "\n")
cat("Excel saved as:  ", excel_file, "\n")
