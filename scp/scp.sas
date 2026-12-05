/*============================================================================
PUBH 531 - Depression and Subjective Cognitive Decline (SCD)
Tennessee adults aged 45+, BRFSS 2023

Structure
Part 0. Setup
Part 1. Data cleaning and recoding
Part 2. Exploratory / descriptive analyses
Part 3. Regression assumption checks
Part 4. Multiple imputation
Part 5. Regression models
Model 1  Crude: SCD = depression
Model 2  Adjusted: SCD = depression + all covariates
Model 3  Interaction: Model 2 + depression x age group
Part 6. Confounding assessment

Reference groups:
dep 0 = no depression
age_cat 1 = 45-54
sex 1 = male
race_cat 1 = White NH
educ_cat 4 = college
inc_cat 4 = $100k+
marital_cat 1 = married
employ_cat 1 = employed
bmi_cat 2 = normal weight
smoke_cat 1 = never
binary covariates 0 = no
============================================================================*/
/*============================================================================
PART 0. SETUP
============================================================================*/
libname project "/home/u64574211/sasuser.v94/Project";

ods graphics on;
options nodate nonumber;

/*============================================================================
PART 1. DATA CLEANING AND RECODING
============================================================================*/
/* DATA step: reads the Tennessee BRFSS file and creates the working dataset
"analysis". No rows are deleted on this step. Every respondent stays in the file so
the survey procedures can use the full sampling design.

Part 1. does three things:

1) turns Don't know / Refused codes into system missing (.)
2) builds the recoded analysis variables
3) define the samples used later */

/* PROC FORMAT defines value labels so output shows words, not codes
(e.g., age_cat 1 prints as "45-54"). Formats are attached to the
variables with the FORMAT statement at the end of the DATA step.

NOTE: once a variable is formatted, ref= and event= options in the
regression procedures must use the label text (e.g., ref='No').
order=internal keeps the levels in numeric order. */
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

    /* 1) Non-answer codes to missing */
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

    /* 2) Recodes */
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

    /* BMI: same 4 categories as _BMI5CAT; */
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

    /* 3) Samples */
    /* age45: respondent is 45+ (the study population) */
    age45=(not missing(age_cat));

    /* analytic_sample: 45+ with valid outcome AND exposure. This is the primary analysis sample */
    analytic_sample=(age45=1 and not missing(scd) and not missing(dep));

    /* cc_sample: analytic sample with NO missing covariates.
    Used for the complete-case sensitivity analysis. */
    cc_sample=(analytic_sample=1 and nmiss(SEXVAR, race_cat, educ_cat, inc_cat,
        marital_cat, employ_cat, htn, bmi_cat, smoke_cat, diab, heavydrink,
        inactive, deaf_bin, stroke)=0);

    /* 4) Value labels and variable labels */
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

/* PROC FREQ (unweighted): confirms the samples give the expected counts.*/
title "Check sample";

proc freq data=analysis;
    tables age45 analytic_sample cc_sample;
run;

/*============================================================================
PART 2. EXPLORATORY AND DESCRIPTIVE ANALYSES
============================================================================*/
/* 2a. Missing data
PROC MEANS with N and NMISS: one table showing how many analytic-
sample respondents are missing each covariate. We will use this as evidence for
using multiple imputation. */
title "Missing covariate data within the analytic sample";

proc means data=analysis n nmiss;
    where analytic_sample=1;
    var educ_cat inc_cat marital_cat employ_cat htn bmi_cat smoke_cat diab
        heavydrink inactive deaf_bin stroke;
run;

/* 2b. Selection bias check
Compares included (n = 3,251) vs excluded (n = 570) adults 45+
on age group, sex, and race/ethnicity.

If p-value >= .05, there is no significant difference between included/excluded adults */
title "Selection bias: included vs excluded adults 45+";

proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables age45 * analytic_sample * (age_cat SEXVAR race_cat) / row chisq;
run;

/* 2c. Univariate descriptives / Table 1
PROC SURVEYFREQ produces unweighted counts and weighted percentages with
95% CIs for every variable. */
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

/* 2d. Bivariate analyses / Tables 1-2
PROC SURVEYFREQ with CHISQ gives the Rao-Scott chi-square test for each cross-tab */
title "Bivariate analyses: depression x SCD (Rao-Scott chi-square)";

/* Depression x SCD, overall and for each age group (Table 2):
full tables with row %, 95% CIs and the chi-square test. */
proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables analytic_sample * dep * scd / row cl chisq nowt nostd;
    tables analytic_sample * age_cat * dep * scd / row cl chisq nowt nostd;
run;

/* Covariate x depression and covariate x SCD */
title "Covariate screening: covariate x depression and x SCD";

proc surveyfreq data=analysis;
    strata _STSTR;
    cluster _PSU;
    weight _LLCPWT;
    tables analytic_sample * (age_cat SEXVAR race_cat educ_cat inc_cat
        marital_cat employ_cat htn bmi_cat smoke_cat diab heavydrink inactive
        deaf_bin stroke) * (dep scd) / col chisq nowt nostd;
run;

/*============================================================================
PART 3. REGRESSION ASSUMPTION CHECKS

- Independence: handled by STRATA/CLUSTER/WEIGHT in PROC SURVEYLOGISTIC.

- Linearity in the logit: not applicable, all predictors are categorical.

- Sample size/Multicollinearity/separation

These are unweighted on purpose because they are about the raw data available
to estimate the model, not population estimates.
============================================================================*/
/* 3a. Sample size: events per variable (EPV)

PROC FREQ counts SCD cases in the analytic sample.*/
title "Events per variable (EPV): SCD cases in the analytic sample";

proc freq data=analysis;
    where analytic_sample=1;
    tables scd;
run;

/* 3b. Perfect separation
PROC FREQ cross-tabs every predictor with SCD. Look for cells with
0 (or very few) SCD cases. A 0 cell can cause perfect separation. */
title "Separation check: predictor x SCD cell counts";

proc freq data=analysis;
    where analytic_sample=1;
    tables (dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat employ_cat
        htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin stroke) * scd /
        norow nocol nopercent;
    /* Interaction cells: SCD by depression within each age group. */
    tables age_cat * dep * scd / norow nocol nopercent;
run;

/* 3c. Multicollinearity: variance inflation factors (VIF)*/
title "Multicollinearity check (VIF)";

proc glmselect data=analysis(where=(cc_sample=1)) outdesign=vif_design noprint;
    /* keep ref numeric */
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

/*============================================================================
PART 4. MULTIPLE IMPUTATION
============================================================================ */

/* DATA step: keep only the analytic sample for imputation.*/
data analytic;
    set analysis;
    where analytic_sample=1;
run;

/* PROC MI (fully conditional specification, FCS):
NIMPUTE=25  creates 25 completed datasets (stacked, _Imputation_ = 1-25)
SEED=531    makes the results reproducible
CLASS       declares the categorical variables
FCS         imputes each incomplete variable in turn from a model on all the others. */
title "Multiple imputation of missing covariates";

proc mi data=analytic nimpute=25 seed=531 out=mi_out;
    class scd dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat
        employ_cat htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin
        stroke;
    fcs logistic(marital_cat employ_cat / link=glogit) logistic(educ_cat inc_cat
        bmi_cat smoke_cat htn diab heavydrink inactive deaf_bin stroke);
    var _LLCPWT scd dep age_cat SEXVAR race_cat educ_cat inc_cat marital_cat
        employ_cat htn bmi_cat smoke_cat diab heavydrink inactive deaf_bin
        stroke;
run;

/* Saves the imputed datasets to the project folder. To be commented out */
data project.mi_out;
    set mi_out;
run;

/* uncomment when imputed dataset is saved. */
/*
data mi_out;
set project.mi_out;
run;
 */
/*============================================================================
PART 5. REGRESSION MODELS
============================================================================*/
/* ---------------------------------------------------------------------------
MODEL 1. CRUDE (Tables 3 and 4, OR column)

SCD = depression only. No covariates means no missing data, so no imputation is needed.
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
    ods output Estimates=crude_est;
run;

/* Crude OR within each age group (Table 3, OR by age). */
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

SCD = depression + all covariates, fit in each of the 25 imputed datasets (BY _Imputation_).
--------------------------------------------------------------------------- */
/* skips printing 25 times */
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
    /* Test all 30 covariates for contrast */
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

Adds dep*age_cat.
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

/* printed output back on */
ods exclude none;

/* POOLING ACROSS IMPUTATIONS (i.e., Rubin's rules)
Combines the 25 imputed-dataset estimates into one aOR with a CI that reflects both sampling and imputation uncertainty. */
data est_mi;
    length Label $32;
    set est_m2_mi est_m3_mi;
    by _Imputation_;
    rename Label=Parameter;
run;

/* Pool: overall aOR (Model 2) and age-specific aORs (Model 3) */
title "Pooled aORs (multiple imputation)";

proc mianalyze parms=est_mi;
    modeleffects DepOR DepOR_45_54 DepOR_55_64 DepOR_65plus;
    ods output ParameterEstimates=pooled;
run;

/* Convert pooled adjusted log-ORs and CI limits to aORs. */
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
MODEL FIT, ANALYTIC SAMPLE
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
PART 6. CONFOUNDING:
% change = |crude OR - aOR| / crude OR x 100.
============================================================================*/

/* Crude OR: last row of crude_est is the analytic-sample domain. */
data crude;
    set crude_est(where=(Estimate ne .)) end=last;
    if last;
    crude_OR=exp(Estimate);
run;

data confounding;
    set crude;
    set pooled_or(where=(Parm='DepOR'));
    pct_change=abs(crude_OR - aOR) / crude_OR * 100;
    confounding=(pct_change >= 10);
run;

title "Confounding: crude OR v pooled aOR";

proc print data=confounding noobs;
    var crude_OR aOR pct_change confounding;
run;
