/*============================================================================
PUBH 531 - Depression and Subjective Cognitive Decline (SCD)
Tennessee adults aged 45+, BRFSS 2023

Structure
Part 0. Setup
Part 1. Data cleaning and recoding            (SCP 3, A.1-A.5)
Part 2. Exploratory / descriptive analyses     (SCP 3, A.2-A.3, B.1-B.2)
Part 3. Regression assumption checks           (SCP 4, A.4)
Part 4. Multiple imputation                    (SCP 3, A.3)
Part 5. Regression models                      (SCP 4, A.1-A.3, A.6, B.1-B.3)
Model 1  Crude:     SCD = depression
Model 2  Adjusted:  SCD = depression + all covariates
Model 3  Interaction: Model 2 + depression x age group
Part 6. Confounding assessment                 (SCP 4, B.2)

Reference groups (match the table shells)
dep 0 = no depression        age_cat 1 = 45-54      SEXVAR 1 = male
race_cat 1 = White NH        educ_cat 4 = college   inc_cat 4 = $100k+
marital_cat 1 = married      employ_cat 1 = employed
bmi_cat 2 = normal weight   smoke_cat 1 = never    binary covariates 0 = no
============================================================================*/
/*============================================================================
PART 0. SETUP
============================================================================*/
/* LIBNAME points SAS at the project folder so the dataset can be read as
project.llcp2023_scp_tn. ODS GRAPHICS ON turns on plots (histograms,
boxplots). NODATE/NONUMBER keep the output clean for the paper. */
libname project "/home/u64574211/sasuser.v94/Project";

ods graphics on;
options nodate nonumber;

/*============================================================================
PART 1. DATA CLEANING AND RECODING
============================================================================*/
/* DATA step: reads the Tennessee BRFSS file and creates the working dataset
"analysis". Nothing is deleted here. Every respondent stays in the file so
the survey procedures can use the full sampling design (domain analysis).
The step does three things:
1) turns Don't know / Refused codes into system missing (.)
2) builds the recoded analysis variables described in SCP 3, A.5
3) creates flags that define the samples used later               */

/* PROC FORMAT defines value labels so output shows words, not codes
(e.g., age_cat 1 prints as "45-54"). Formats are attached to the
variables with the FORMAT statement at the end of the DATA step.
NOTE: once a variable is formatted, REF= and EVENT= options in the
regression procedures must use the label text (e.g., ref='No'), and
ORDER=INTERNAL keeps the levels in numeric order.                   */
proc format;
    value yesno 0='No' 1='Yes';
    value sexf 1='Male' 2='Female';
    value agef 1='45-54' 2='55-64' 3='65+';
    value racef 1='White NH' 2='Black NH' 3='Hispanic' 4='Other NH';
    value educf 1='Less than high school' 2='High school/GED' 3='Some college'
        4='College graduate';
    value incf 1='<$25,000' 2='$25,000-<$50,000' 3='$50,000-<$100,000'
        4='$100,000+';
    value maritalf 1='Married' 2='Unmarried couple' 3='Previously married'
        4='Never married';
    value employf 1='Employed' 2='Unemployed' 3='Retired' 4='Unable to work'
        5='Other';
    value bmif 1='Underweight' 2='Normal weight' 3='Overweight' 4='Obese';
    value smokef 1='Never' 2='Former' 3='Current';
    value activef 0='Active' 1='Inactive';
    value samplef 0='Excluded' 1='Included';
run;

data analysis;
    set project.llcp2023_scp_tn;

    /* 1) Non-answer codes to missing ------------------------------------ */
    if CIMEMLO1 in (7,9) then CIMEMLO1=.;
    if ADDEPEV3 in (7,9) then ADDEPEV3=.;
    if DIABETE4 in (7,9) then DIABETE4=.;
    if DEAF in (7,9) then DEAF=.;
    if CVDSTRK3 in (7,9) then CVDSTRK3=.;
    if BPHIGH6 in (2,4,7,9) then BPHIGH6=.; /* 2,4 per Table 1 decision */
    if EDUCA=9 then EDUCA=.;
    if MARITAL=9 then MARITAL=.;
    if EMPLOY1=9 then EMPLOY1=.;
    if _SMOKER3=9 then _SMOKER3=.;
    if _RFDRHV8=9 then _RFDRHV8=.;
    if _TOTINDA=9 then _TOTINDA=.;
    if INCOME3 in (77,99) then INCOME3=.;

    /* 2) Recodes (SCP 3, A.5) ------------------------------------------- */
    if CIMEMLO1=1 then scd=1;
    else if CIMEMLO1=2 then scd=0;
    if ADDEPEV3=1 then dep=1;
    else if ADDEPEV3=2 then dep=0;
    if _AGE_G in (4,5,6) then age_cat=_AGE_G - 3; /* 1=45-54 2=55-64 3=65+ */
    if _IMPRACE=1 then race_cat=1;
    else if _IMPRACE=2 then race_cat=2;
    else if _IMPRACE=5 then race_cat=3;
    else if _IMPRACE in (3,4,6) then race_cat=4;

    if EDUCA in (1,2,3) then educ_cat=1;
    else if EDUCA=4 then educ_cat=2;
    else if EDUCA=5 then educ_cat=3;
    else if EDUCA=6 then educ_cat=4;

    if INCOME3 in (1,2,3,4) then inc_cat=1;
    else if INCOME3 in (5,6) then inc_cat=2;
    else if INCOME3 in (7,8) then inc_cat=3;
    else if INCOME3 in (9,10,11) then inc_cat=4;

    if MARITAL=1 then marital_cat=1;
    else if MARITAL=6 then marital_cat=2;
    else if MARITAL in (2,3,4) then marital_cat=3;
    else if MARITAL=5 then marital_cat=4;

    if EMPLOY1 in (1,2) then employ_cat=1;
    else if EMPLOY1 in (3,4) then employ_cat=2;
    else if EMPLOY1=7 then employ_cat=3;
    else if EMPLOY1=8 then employ_cat=4;
    else if EMPLOY1 in (5,6) then employ_cat=5;

    if _SMOKER3=4 then smoke_cat=1;
    else if _SMOKER3=3 then smoke_cat=2;
    else if _SMOKER3 in (1,2) then smoke_cat=3;

    /* BMI: same 4 categories as _BMI5CAT; renamed to match the recode table */
    bmi_cat=_BMI5CAT;

    if BPHIGH6=1 then htn=1;
    else if BPHIGH6=3 then htn=0;
    if DIABETE4=1 then diab=1;
    else if DIABETE4 in (2,3,4) then diab=0;
    if _RFDRHV8=2 then heavydrink=1;
    else if _RFDRHV8=1 then heavydrink=0;
    if _TOTINDA=2 then inactive=1;
    else if _TOTINDA=1 then inactive=0;
    if DEAF=1 then deaf_bin=1;
    else if DEAF=2 then deaf_bin=0;
    if CVDSTRK3=1 then stroke=1;
    else if CVDSTRK3=2 then stroke=0;

    /* 3) Sample flags --------------------------------------------------- */
    /* age45: respondent is 45+ (the study population) */
    age45=(not missing(age_cat));

    /* analytic_sample: 45+ with valid outcome AND exposure (n = 3,251).
    This is the primary analysis sample; covariates are imputed within it. */
    analytic_sample=(age45=1 and not missing(scd) and not missing(dep));

    /* cc_sample: analytic sample with NO missing covariates (n = 2,485).
    Used only for the complete-case sensitivity analysis. */
    cc_sample=(analytic_sample=1 and nmiss(SEXVAR, race_cat, educ_cat, inc_cat,
        marital_cat, employ_cat, htn, bmi_cat, smoke_cat, diab, heavydrink,
        inactive, deaf_bin, stroke)=0);

    /* 4) Value labels (PROC FORMAT above) and variable labels ------------ */
    format scd dep htn diab heavydrink deaf_bin stroke yesno. SEXVAR sexf.
        age_cat agef. race_cat racef. educ_cat educf. inc_cat incf. marital_cat
        maritalf. employ_cat employf. bmi_cat bmif. smoke_cat smokef. inactive
        activef. age45 analytic_sample cc_sample samplef.;

    label scd='Subjective cognitive decline' dep='Diagnosed depression'
        age_cat='Age group' SEXVAR='Sex' race_cat='Race/ethnicity'
        educ_cat='Education' inc_cat='Household income'
        marital_cat='Marital status' employ_cat='Employment status'
        htn='Hypertension' bmi_cat='BMI category' smoke_cat='Smoking status'
        diab='Diabetes' heavydrink='Heavy drinking'
        inactive='Physical inactivity' deaf_bin='Hearing difficulty'
        stroke='Stroke' age45='Aged 45+' analytic_sample='Analytic sample'
        cc_sample='Complete-case sample';
run;

/* PROC FREQ (unweighted): confirms the flags give the expected counts.
Expect analytic_sample = 1 for 3,251 and cc_sample = 1 for 2,485. */
title "Check sample flags";

proc freq data=analysis;
    tables age45 analytic_sample cc_sample;
run;

/*============================================================================
PART 2. EXPLORATORY AND DESCRIPTIVE ANALYSES
============================================================================*/
/* ---- 2a. Missing data (SCP 3, A.2) -------------------------------------
PROC MEANS with N and NMISS: one compact table showing how many analytic-
sample respondents are missing each covariate. This is the evidence for
imputing covariates (income ~17%, BMI ~5.5%).                          */
title "Missing covariate data within the analytic sample";

proc means data=analysis n nmiss;
    where analytic_sample=1;
    var educ_cat inc_cat marital_cat employ_cat htn bmi_cat smoke_cat diab
        heavydrink inactive deaf_bin stroke;
run;

/* PROC MI with NIMPUTE=0 imputes nothing; it only prints the missing-data
pattern table (which combinations of variables are missing together).
Clustered patterns (e.g., the same people missing income and BMI) help
judge whether missingness is plausibly MAR.                            */
title "Missing data patterns (no imputation)";

proc mi data=analysis(where=(analytic_sample=1)) nimpute=0;
    var educ_cat inc_cat marital_cat employ_cat htn bmi_cat smoke_cat diab
        heavydrink inactive deaf_bin stroke;
    ods select MissPattern;
run;

/* ---- 2b. Selection bias check (SCP 3, A.3) -----------------------------
PROC SURVEYFREQ compares the 3,251 included respondents with the 570
adults 45+ excluded for missing SCD or depression, on age, sex, and
race/ethnicity (complete for everyone). ROW gives % within included vs
excluded; CHISQ gives the Rao-Scott chi-square test. Read the age45 = 1
tables. Significant differences suggest the analytic sample is not fully
representative and should be noted as a limitation.                    */
title "Selection bias: included vs excluded adults 45+";

proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables age45 * analytic_sample * (age_cat SEXVAR race_cat) / row chisq;
run;

/* ---- 2c. Univariate descriptives (SCP 3, B.1; Table 1) -----------------
PROC SURVEYFREQ produces unweighted counts and weighted percentages with
95% CIs (CL) for every variable. Crossing with analytic_sample is the
domain approach: read the analytic_sample = 1 rows. The second TABLES
statement gives SCD and depression within each age group.
NOWT and NOSTD drop the weighted-frequency and standard-deviation columns,
leaving unweighted n, weighted %, and 95% CI (what Table 1 needs).     */
title "Weighted frequencies, analytic sample";

proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables analytic_sample * (scd dep age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke) / row cl nowt nostd;
    tables analytic_sample * age_cat * (scd dep) / row cl nowt nostd;
run;

/* PROC SURVEYMEANS describes continuous BMI (_BMI5, the source of
bmi_cat): weighted mean, median, quartiles, min/max, histogram, and
boxplot. DOMAIN restricts estimates to the analytic sample while keeping
the full design. _BMI5 has two implied decimals (2534 = BMI 25.34).    */
title "Continuous BMI (_BMI5), analytic sample";

proc surveymeans data=analysis mean stderr clm median q1 q3 min max
    plots=(histogram boxplot);
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    domain analytic_sample;
    var _BMI5;
run;

/* ---- 2d. Bivariate analyses (SCP 3, B.2; Tables 1-2) -------------------
PROC SURVEYFREQ with CHISQ gives the Rao-Scott chi-square test for each
cross-tab. Depression x SCD is the primary association; repeating it
within age groups is the preliminary effect-modification check (Table 2).
Covariate x depression and covariate x SCD tables screen for potential
confounders (associated with both).                                    */
title "Bivariate analyses: depression x SCD (Rao-Scott chi-square)";

/* Depression x SCD, overall and within each age group (Table 2):
full tables with row %, 95% CIs, and the chi-square test.             */
proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables analytic_sample * dep * scd / row cl chisq nowt nostd;
    tables analytic_sample * age_cat * dep * scd / row cl chisq nowt nostd;
run;

/* Covariate screening: each covariate x depression and x SCD. Only the
test result matters here, so ODS SELECT CHISQ prints just the Rao-Scott
chi-square tables; ODS SELECT ALL turns full output back on after.    */
title "Covariate screening: covariate x depression and x SCD";

ods select ChiSq;

proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables analytic_sample * (age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke) * (dep scd) / chisq;
run;
ods select all;

/*============================================================================
PART 3. REGRESSION ASSUMPTION CHECKS (SCP 4, A.4)
Independence: handled by STRATA/CLUSTER/WEIGHT in PROC SURVEYLOGISTIC.
Linearity in the logit: not applicable (all predictors categorical).
The checks below cover sample size, separation, and multicollinearity.
These are unweighted on purpose: they are about the raw data available
to estimate the model, not population estimates.
============================================================================*/
/* ---- 3a. Sample size: events per variable (EPV) -----------------------
PROC FREQ counts SCD cases in the analytic sample. The adjusted model with
the interaction has about 33 parameters, so at least 330 SCD cases are
needed (EPV >= 10; each non-reference category level counts). If fewer,
collapse categories (SCP 4, A.5). */
title "Events per variable (EPV): SCD cases in the analytic sample";

proc freq data=analysis;
    where analytic_sample=1;
    tables scd;
run;

/* ---- 3b. Perfect separation --------------------------------------------
PROC FREQ cross-tabulates every predictor with SCD. Look for cells with
0 (or very few) SCD cases. A zero cell can cause perfect separation:
the model cannot estimate that OR (SAS also prints a separation warning
in the log). Fix: collapse the sparse category (SCP 4, A.5).           */
title "Separation check: predictor x SCD cell counts";

proc freq data=analysis;
    where analytic_sample=1;
    tables (dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat employ_cat
        htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin stroke) * scd /
        norow nocol nopercent;
    /* Interaction cells: SCD by depression within each age group.
    (A crossed term like dep*age_cat cannot go inside the parenthesized
    list above, so it gets its own TABLES request.)                     */
    tables age_cat * dep * scd / norow nocol nopercent;
run;

/* ---- 3c. Multicollinearity: variance inflation factors -----------------
PROC SURVEYLOGISTIC does not report VIFs, and PROC REG cannot read
categorical variables directly. So:
Step 1. PROC GLMSELECT (SELECTION=NONE, so nothing is selected) only
builds the dummy variables for each category (OUTDESIGN=) and
stores their names in the macro variable &_GLSMOD.
Step 2. PROC REG fits a linear model on those dummies purely to get VIF
and TOL (tolerance). The outcome does not matter for VIFs; only
the predictors do. Flag any VIF > 10. Likely pairs to watch:
income/education and age group/employment (retired).        */
title "Multicollinearity check (VIF)";

proc glmselect data=analysis(where=(cc_sample=1)) outdesign=vif_design noprint;
    /* Remove formats in this step only: keeps REF= numeric and the dummy
    variable names simple (e.g., age_cat_2).                          */
    format age_cat SEXVAR race_cat educ_cat inc_cat marital_cat employ_cat
        bmi_cat smoke_cat;
    class age_cat(ref='1') SEXVAR(ref='1') race_cat(ref='1') educ_cat(ref='4')
        inc_cat(ref='4') marital_cat(ref='1') employ_cat(ref='1')
        bmi_cat(ref='2') smoke_cat(ref='1') / param=ref;
    model scd=dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat
        employ_cat htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin
        stroke / selection=none;
run;

proc reg data=vif_design;
    model scd=&_GLSMOD / vif tol;
    run;
quit;

/* ---- 3d. Influential observations (SCP 3 outlier plan) -----------------
PROC SURVEYLOGISTIC does not give case-level diagnostics, so an
UNWEIGHTED PROC LOGISTIC with the same model saves residuals and
influence statistics (OUTPUT): Pearson (RESCHI) and deviance (RESDEV)
residuals, leverage (H), and C-bar (CBAR, overall influence on the
estimates). Flagged cases are reviewed, not deleted.                   */
title "Influence diagnostics (unweighted, complete cases)";

proc logistic data=analysis(where=(cc_sample=1));
    class dep(ref='No') age_cat(ref='45-54') SEXVAR(ref='Male')
        race_cat(ref='White NH') educ_cat(ref='College graduate')
        inc_cat(ref='$100,000+') marital_cat(ref='Married')
        employ_cat(ref='Employed') htn(ref='No') bmi_cat(ref='Normal weight')
        smoke_cat(ref='Never') diab(ref='No') heavydrink(ref='No')
        inactive(ref='Active') deaf_bin(ref='No') stroke(ref='No') / param=ref
        order=internal;
    model scd(event='Yes')=dep age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke;
    output out=diag p=phat reschi=pearson resdev=deviance h=leverage cbar=cbar;
run;

/* DATA step flags large residuals (|residual| > 3); PROC FREQ counts them;
PROC SORT + PROC PRINT list the 20 most influential cases by C-bar.     */
data diag_flags;
    set diag;
    flag_resid=(abs(pearson) > 3 or abs(deviance) > 3);
run;

proc freq data=diag_flags;
    tables flag_resid;
run;

proc sort data=diag out=diag_sorted;
    by descending cbar;
run;

proc print data=diag_sorted(obs=20);
    var SEQNO scd dep age_cat race_cat educ_cat inc_cat phat pearson deviance
        cbar;
run;

/*============================================================================
PART 4. MULTIPLE IMPUTATION (SCP 3, A.3)
Covariates are imputed; the outcome and exposure are not (respondents
missing either are already outside the analytic sample).
============================================================================*/

/* DATA step: keep only the analytic sample for imputation. Imputation is
done within these 3,251 respondents, so the imputed datasets are a subset
of the full file (an accepted approximation; noted in SCP 3).          */
data analytic;
    set analysis;
    where analytic_sample=1;
run;

/* PROC MI (fully conditional specification, FCS):
NIMPUTE=25  creates 25 completed datasets (stacked, _Imputation_ = 1-25)
SEED=531    makes the results reproducible
CLASS       declares the categorical variables
FCS         imputes each incomplete variable in turn from a model on all
the others, cycling NBITER=20 times.
LOGISTIC(...)            ordinal/binary variables
LOGISTIC(... / LINK=GLOGIT) nominal variables (marital
status, employment)
LIKELIHOOD=AUGMENT       guards against separation (empty category
combinations) inside the imputation models.
VAR         every variable in the imputation model: the survey weight,
the outcome, the exposure, and all covariates. Complete
variables are listed first and only serve as predictors. */
title "Multiple imputation of missing covariates";

proc mi data=analytic nimpute=25 seed=531 out=mi_out;
    class scd dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat
        employ_cat htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin
        stroke;
    fcs nbiter=20 logistic(marital_cat employ_cat / link=glogit)
        logistic(educ_cat inc_cat bmi_cat smoke_cat htn diab heavydrink inactive
        deaf_bin stroke);
    var _LLCPWT scd dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat
        employ_cat htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin
        stroke;
run;

/*============================================================================
PART 5. REGRESSION MODELS (SCP 4)
All models: PROC SURVEYLOGISTIC with STRATA/CLUSTER/WEIGHT (A.1).
Measure of association: OR (crude) and aOR (adjusted) with 95% CI (A.2).
Significance: Wald tests; multi-level predictors tested jointly in the
"Type 3 Analysis of Effects" table (A.3).
Model fit: the "Likelihood Ratio" row of the "Testing Global Null
Hypothesis" table is the Rao-Scott design-corrected LR test (A.6).

Common statements
CLASS ... / PARAM=REF   reference-cell coding; each REF= sets the
comparison group (matches the table shells)
MODEL scd(EVENT='Yes')  models the odds of SCD = yes
ESTIMATE ... / EXP CL   returns the depression OR (exp of the
coefficient) with its 95% CI; saved with ODS
OUTPUT so the ORs can be pooled and compared
============================================================================*/
/* ---------------------------------------------------------------------------
MODEL 1. CRUDE (Tables 3 and 4, OR column)
SCD = depression only. No covariates means no missing data, so no
imputation is needed. DOMAIN analytic_sample keeps the full design;
NOMCAR keeps respondents outside the domain in the variance calculation.
Read the analytic_sample = 1 results.
--------------------------------------------------------------------------- */
title "Model 1: crude";

proc surveylogistic data=analysis nomcar;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    domain analytic_sample;
    class dep(ref='No') / param=ref order=internal;
    model scd(event='Yes')=dep;
    estimate 'DepOR' dep 1 / exp cl;
    ods output Estimates=est_m1;
run;

/* Crude OR within each age group (Table 3, OR columns by age). Same model,
with age group as an additional domain.                                */
title "Model 1: crude OR within each age group";

proc surveylogistic data=analysis nomcar;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    domain analytic_sample*age_cat;
    class dep(ref='No') / param=ref order=internal;
    model scd(event='Yes')=dep;
    estimate 'DepOR' dep 1 / exp cl;
run;

/* ---------------------------------------------------------------------------
MODEL 2. ADJUSTED, PRIMARY ANALYSIS (multiple imputation)
SCD = depression + all covariates, fit in each of the 25 imputed datasets
(BY _Imputation_). The CONTRAST tests all covariate terms jointly (= 0):
the Wald test of Model 2 vs Model 1 (A.6). Each row is one covariate
parameter (non-reference level), 30 rows in total.
--------------------------------------------------------------------------- */
/* ODS EXCLUDE ALL: with BY _Imputation_, every table would print 25 times,
which can stall SAS Studio. This stops the printing for Models 2 and 3;
the ODS OUTPUT datasets used for pooling are still created. Printing is
turned back on (ODS EXCLUDE NONE) after Model 3. The pooled results from
PROC MIANALYZE are what get reported.                                  */
ods exclude all;

title "Model 2: adjusted (multiple imputation)";

proc surveylogistic data=mi_out;
    by _Imputation_;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    class dep(ref='No') age_cat(ref='45-54') SEXVAR(ref='Male')
        race_cat(ref='White NH') educ_cat(ref='College graduate')
        inc_cat(ref='$100,000+') marital_cat(ref='Married')
        employ_cat(ref='Employed') htn(ref='No') bmi_cat(ref='Normal weight')
        smoke_cat(ref='Never') diab(ref='No') heavydrink(ref='No')
        inactive(ref='Active') deaf_bin(ref='No') stroke(ref='No') / param=ref
        order=internal;
    model scd(event='Yes')=dep age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke;
    estimate 'DepOR' dep 1 / exp cl;
    contrast 'All covariates (Model 2 vs 1)' age_cat 1 0, age_cat 0 1, SEXVAR 1,
        race_cat 1 0 0, race_cat 0 1 0, race_cat 0 0 1, educ_cat 1 0 0, educ_cat
        0 1 0, educ_cat 0 0 1, inc_cat 1 0 0, inc_cat 0 1 0, inc_cat 0 0 1,
        marital_cat 1 0 0, marital_cat 0 1 0, marital_cat 0 0 1, employ_cat 1 0
        0 0, employ_cat 0 1 0 0, employ_cat 0 0 1 0, employ_cat 0 0 0 1, htn 1,
        bmi_cat 1 0 0, bmi_cat 0 1 0, bmi_cat 0 0 1, smoke_cat 1 0, smoke_cat 0
        1, diab 1, heavydrink 1, inactive 1, deaf_bin 1, stroke 1;
    ods output Estimates=est_m2_mi GlobalTests=gt_m2_mi ContrastTest=ct_m2_mi;
run;

/* ---------------------------------------------------------------------------
MODEL 3. ADJUSTED + INTERACTION, PRIMARY ANALYSIS (multiple imputation)
Adds dep*age_cat (B.1). The "Type 3 Analysis of Effects" row for
dep*age_cat is the joint Wald test of the two interaction terms
(Model 3 vs Model 2).

Age-specific aORs combine coefficients (see the algebra in B.1):
45-54:  exp(b_dep)
55-64:  exp(b_dep + b_dep*55-64)
65+:    exp(b_dep + b_dep*65+)
In each ESTIMATE, "dep 1" picks b_dep and "dep*age_cat 1 0" / "0 1" add
the 55-64 / 65+ interaction coefficient.
--------------------------------------------------------------------------- */
title "Model 3: adjusted + depression x age group (multiple imputation)";

proc surveylogistic data=mi_out;
    by _Imputation_;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    class dep(ref='No') age_cat(ref='45-54') SEXVAR(ref='Male')
        race_cat(ref='White NH') educ_cat(ref='College graduate')
        inc_cat(ref='$100,000+') marital_cat(ref='Married')
        employ_cat(ref='Employed') htn(ref='No') bmi_cat(ref='Normal weight')
        smoke_cat(ref='Never') diab(ref='No') heavydrink(ref='No')
        inactive(ref='Active') deaf_bin(ref='No') stroke(ref='No') / param=ref
        order=internal;
    model scd(event='Yes')=dep age_cat dep*age_cat SEXVAR race_cat educ_cat
        inc_cat marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink
        inactive deaf_bin stroke;
    estimate 'DepOR_45_54' dep 1 / exp cl;
    estimate 'DepOR_55_64' dep 1 dep*age_cat 1 0 / exp cl;
    estimate 'DepOR_65plus' dep 1 dep*age_cat 0 1 / exp cl;
    ods output Estimates=est_m3_mi Type3=type3_m3_mi GlobalTests=gt_m3_mi;
run;

/* Turn printed output back on for the pooled results and everything after. */
ods exclude none;

/* ---------------------------------------------------------------------------
POOLING ACROSS IMPUTATIONS (PROC MIANALYZE, Rubin's rules)
Each imputed dataset gives slightly different estimates. MIANALYZE
combines the 25 log-OR estimates and standard errors into one estimate
whose CI reflects both sampling and imputation uncertainty.
One DATA step stacks both models' estimates, one MIANALYZE pools them,
and one DATA step converts the pooled log-ORs to aORs.
--------------------------------------------------------------------------- */

/* DATA step: stacks the 25 imputed-dataset estimates from both models
into one dataset. MIANALYZE requires the estimate names in a column
called Parameter, so Label is renamed. LENGTH keeps the longer Model 3
labels (e.g., DepOR_65plus) from being cut off. MIANALYZE uses only
_Imputation_, Parameter, Estimate, and StdErr.
BY _Imputation_ interleaves the two datasets so each imputation's four
estimates sit together; MIANALYZE reads one imputation at a time and
needs all of them in that imputation's block.                         */
data est_mi;
    length Label $32;
    set est_m2_mi est_m3_mi;
    by _Imputation_;
    rename Label=Parameter;
run;

/* PROC MIANALYZE pools each estimate's 25 values into one (Rubin's
rules): the overall aOR (Model 2) and the three age-specific aORs
(Model 3). Results are on the log-odds scale.                        */
title "Pooled aORs (multiple imputation)";

proc mianalyze parms=est_mi;
    modeleffects DepOR DepOR_45_54 DepOR_55_64 DepOR_65plus;
    ods output ParameterEstimates=pooled;
run;

/* DATA step: exp() converts the pooled log-ORs and CI limits to aORs. */
data pooled_or;
    set pooled;
    aOR=exp(Estimate);
    aOR_LCL=exp(LCLMean);
    aOR_UCL=exp(UCLMean);
run;

proc print data=pooled_or noobs;
    var Parm aOR aOR_LCL aOR_UCL Probt;
run;

/* ---------------------------------------------------------------------------
MODEL FIT, ANALYTIC SAMPLE (SCP 4, A.6)
Each test was run once in every imputed dataset. PROC MEANS reports the
number of datasets (N) and the smallest and largest F value and p-value
across the 25, so each result is described as a range (e.g., "p < .0001
in all 25 imputations"). Model 1 uses no imputation; its Rao-Scott LR
test is in the Model 1 output above.
Overall fit:  Rao-Scott likelihood ratio test (Likelihood Ratio row of
the Testing Global Null Hypothesis table)
Model 2 vs 1: Wald test of all covariates (CONTRAST)
Model 3 vs 2: Wald test of the interaction (Type 3, dep*age_cat)
--------------------------------------------------------------------------- */
title "Model 2: Rao-Scott likelihood ratio test across imputations";

proc means data=gt_m2_mi n min max;
    where Test='Likelihood Ratio';
    var FValue ProbF;
run;

title "Model 3: Rao-Scott likelihood ratio test across imputations";

proc means data=gt_m3_mi n min max;
    where Test='Likelihood Ratio';
    var FValue ProbF;
run;

title "Model 2 vs Model 1: Wald test of all covariates across imputations";

proc means data=ct_m2_mi n min max;
    var FValue ProbF;
run;

title "Model 3 vs Model 2: Wald test of the interaction across imputations";

proc means data=type3_m3_mi n min max;
    where Effect='dep*age_cat';
    var FValue ProbF;
run;

/* ---------------------------------------------------------------------------
SENSITIVITY ANALYSIS: COMPLETE CASE (n = 2,485)
Models 2 and 3 refit on respondents with no missing covariates, using
DOMAIN cc_sample (with NOMCAR) instead of subsetting. These fit
statistics come from a single dataset, so the Rao-Scott LR test, the
all-covariates CONTRAST, and the Type 3 interaction test are directly
reportable (Table 4).
--------------------------------------------------------------------------- */
title "Sensitivity, Model 2: adjusted (complete case)";

proc surveylogistic data=analysis nomcar;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    domain cc_sample;
    class dep(ref='No') age_cat(ref='45-54') SEXVAR(ref='Male')
        race_cat(ref='White NH') educ_cat(ref='College graduate')
        inc_cat(ref='$100,000+') marital_cat(ref='Married')
        employ_cat(ref='Employed') htn(ref='No') bmi_cat(ref='Normal weight')
        smoke_cat(ref='Never') diab(ref='No') heavydrink(ref='No')
        inactive(ref='Active') deaf_bin(ref='No') stroke(ref='No') / param=ref
        order=internal;
    model scd(event='Yes')=dep age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke;
    estimate 'DepOR' dep 1 / exp cl;
    contrast 'All covariates (Model 2 vs 1)' age_cat 1 0, age_cat 0 1, SEXVAR 1,
        race_cat 1 0 0, race_cat 0 1 0, race_cat 0 0 1, educ_cat 1 0 0, educ_cat
        0 1 0, educ_cat 0 0 1, inc_cat 1 0 0, inc_cat 0 1 0, inc_cat 0 0 1,
        marital_cat 1 0 0, marital_cat 0 1 0, marital_cat 0 0 1, employ_cat 1 0
        0 0, employ_cat 0 1 0 0, employ_cat 0 0 1 0, employ_cat 0 0 0 1, htn 1,
        bmi_cat 1 0 0, bmi_cat 0 1 0, bmi_cat 0 0 1, smoke_cat 1 0, smoke_cat 0
        1, diab 1, heavydrink 1, inactive 1, deaf_bin 1, stroke 1;
run;

title "Sensitivity, Model 3: adjusted + interaction (complete case)";

proc surveylogistic data=analysis nomcar;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    domain cc_sample;
    class dep(ref='No') age_cat(ref='45-54') SEXVAR(ref='Male')
        race_cat(ref='White NH') educ_cat(ref='College graduate')
        inc_cat(ref='$100,000+') marital_cat(ref='Married')
        employ_cat(ref='Employed') htn(ref='No') bmi_cat(ref='Normal weight')
        smoke_cat(ref='Never') diab(ref='No') heavydrink(ref='No')
        inactive(ref='Active') deaf_bin(ref='No') stroke(ref='No') / param=ref
        order=internal;
    model scd(event='Yes')=dep age_cat dep*age_cat SEXVAR race_cat educ_cat
        inc_cat marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink
        inactive deaf_bin stroke;
    estimate 'DepOR_45_54' dep 1 / exp cl;
    estimate 'DepOR_55_64' dep 1 dep*age_cat 1 0 / exp cl;
    estimate 'DepOR_65plus' dep 1 dep*age_cat 0 1 / exp cl;
run;

/*============================================================================
PART 6. CONFOUNDING ASSESSMENT (SCP 4, B.2; Table 4 note)
% change = |crude OR - aOR| / crude OR x 100. A change of 10% or more
indicates confounding (Greenland, 1989).
DATA step: reads the crude OR (Model 1) and the pooled aOR (Model 2),
then computes the % change and a 0/1 confounding flag.
============================================================================*/

/* est_m1 holds two crude fits: all usable observations first, then the
analytic_sample = 1 domain last. END=LAST / IF LAST keeps the domain row.
Estimate is the log-OR; exp() converts it to the crude OR. */
data crude;
    set est_m1(where=(Estimate ne .)) end=last;
    if last;
    crude_OR=exp(Estimate);
run;

/* crude_OR and aOR have unique names, so they are not affected when the
two datasets' shared columns (Estimate, StdErr, ...) overlap. PROC PRINT
below shows only the four columns of interest.                       */
data confounding;
    set crude;
    set pooled_or(where=(Parm='DepOR'));
    pct_change=abs(crude_OR - aOR) / crude_OR * 100;
    confounding=(pct_change >= 10);
run;

title "Confounding: crude OR vs pooled aOR";

proc print data=confounding noobs;
    var crude_OR aOR pct_change confounding;
run;

title;
