# Predicting Loan Default Using Logistic Regression, Decision Trees, Random Forests, and SMOTE-Based Oversampling

Predicting which borrowers will default on a loan using logistic regression, decision trees, random forests, and a SMOTE-balanced random forest. The project focuses on a common problem in credit risk modeling: only 3.3% of customers default, so a model can look 97% accurate while missing most defaulters.

Course project for **DSCI-724 Data Mining for Managers**, MBA in Business Analytics, University of South Dakota (Fall 2025).

## Business problem

Banks need to identify high-risk borrowers before approving a loan. Missing a defaulter (false negative) usually costs far more than sending a safe applicant to manual review (false positive). The goal was to build a model that catches more real defaulters without giving up too much overall accuracy.

## Data

| Item | Detail |
|---|---|
| Source | [Loan Default Prediction dataset on Kaggle](https://www.kaggle.com/datasets/kmldas/loan-default-prediction) (`Default_Fin.csv`, synthetic data) |
| Size | 10,000 customers, no missing values |
| Target | `Defaulted.` (1 = defaulted, 0 = did not). 333 defaults (3.3%) vs 9,667 non-defaults |
| Predictors | `Employed` (0/1), `Bank.Balance`, `Annual.Salary` |

The dataset is not included in this repository. Download it from Kaggle and place it at `data/Default_Fin.csv` before running the script.

## Approach

1. **Exploratory analysis:** boxplots, Tukey five-number summaries, descriptive statistics, frequency counts, and a Pearson correlation heatmap.
2. **Multicollinearity check:** all pairwise correlations below |0.8| and all VIF values below 2.7.
3. **Stratified 70/30 train/test split** (7,001 / 2,999 rows) so both sets keep the 3.3% default rate.
4. **Four models:**
   - Logistic regression (baseline)
   - Decision tree (`rpart`)
   - Random forest (`randomForest`, 500 trees)
   - Random forest trained on SMOTE-oversampled data (`smotefamily`), which raised the default share in the training set from 3.3% to 17.2%
5. **Tuning:** 10-fold cross-validation for tree depth, minsplit/cp, and random forest `mtry`.
6. **Evaluation on the untouched, imbalanced test set:** accuracy, precision, recall, F1, ROC-AUC, confusion matrices, plus logistic regression diagnostics.

## Results (test set, n = 2,999)

| Model | Accuracy | Precision | Recall | F1 | AUC |
|---|---|---|---|---|---|
| Logistic regression | 0.974 | 0.692 | 0.364 | 0.477 | **0.956** |
| Decision tree | 0.974 | 0.700 | 0.354 | 0.470 | 0.808 |
| Random forest | 0.967 | 0.493 | 0.364 | 0.419 | 0.896 |
| **Random forest + SMOTE** | 0.946 | 0.332 | **0.636** | 0.436 | 0.933 |

![ROC curve comparison](Plot/11_roc_comparison.png)

## Key findings

- **Accuracy alone is misleading here.** All three baseline models scored about 97% accuracy but caught only about one in three defaulters (recall 0.35 to 0.36).
- **SMOTE nearly doubled defaulter detection.** The SMOTE-trained random forest caught 63 of 99 defaulters in the test set (recall 0.636, up from 0.364), at the cost of more false alarms (precision fell from 0.49 to 0.33).
- **Logistic regression ranked risk best overall** (AUC 0.956), so it remains a strong, interpretable choice if the decision threshold is tuned.
- **Bank balance is the dominant predictor** across models. Annual salary added little once balance and employment were included (not significant in the logistic regression, p = 0.95).
- **Model choice depends on the business cost of errors.** The SMOTE random forest was selected because a missed defaulter is usually costlier than an extra manual review.

<p float="left">
  <img src="Plot/10_confusion_matrix_rf_smote.png" width="48%" alt="Confusion matrix, random forest with SMOTE"/>
  <img src="Plot/12_variable_importance_rf_smote.png" width="48%" alt="Variable importance, random forest with SMOTE"/>
</p>

## Limitations and next steps

- The data is synthetic with only three predictors. In this dataset, higher bank balances are associated with higher default risk, which likely reflects how the data was generated rather than real borrower behavior.
- One train/test split and a fixed 0.5 threshold. Next steps: threshold tuning based on the cost of errors, repeated cross-validation, and trying XGBoost, cost-sensitive learning, or other resampling methods (ADASYN, undersampling).

## Tools

R, RStudio, caret, rpart, rpart.plot, randomForest, smotefamily, pROC, corrplot, ggplot2, car

## Repository structure

```
├── README.md
├── loan_default_analysis_with_outputs.R     # full analysis: EDA, models, tuning, SMOTE, evaluation
├── Plot/                      # charts produced by the R script (PNG)
└── Report Folder/
    ├── Final_Report_Loan_Default_Prediction.pdf
    ├── Project_Proposal.pdf
    └── Project_Work_Plan.pdf
```

**Reports:** [Final report](Report%20Folder/Final_Report_Loan_Default_Prediction.pdf) · [Project proposal](Report%20Folder/Project_Proposal.pdf) · [Work plan](Report%20Folder/Project_Work_Plan.pdf)

## How to run

1. Install [R](https://cran.r-project.org/) and [RStudio](https://posit.co/download/rstudio-desktop/).
2. Clone or download this repository.
3. Download `Default_Fin.csv` from [Kaggle](https://www.kaggle.com/datasets/kmldas/loan-default-prediction) and save it as `data/Default_Fin.csv`.
4. Install the packages:
   ```r
   install.packages(c("caret", "corrplot", "ggplot2", "pROC", "rpart",
                      "rpart.plot", "randomForest", "smotefamily", "car"))
   ```
5. Open `loan_default_analysis_with_outputs.R`, set the working directory to the repository folder (**Session > Set Working Directory > To Source File Location**), and run the script.

Random seeds are fixed (`set.seed(123)`), but small differences can appear across R and package versions.

## Author

**Azharul Islam**, MBA in Business Analytics candidate (December 2026), University of South Dakota.
