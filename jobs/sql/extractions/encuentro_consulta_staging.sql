SET sql_safe_updates = 0;

set @locale = 'es';
set @partition = '${partitionNum}';

SET @consultEncTypeId = (select encounter_type_id from encounter_type et where uuid = 'aa61d509-6e76-4036-a65d-7813c0c3b752');
set @yes = concept_from_mapping('PIH','1065');
set @no = concept_from_mapping('PIH','1066');
set @symptom_present = concept_from_mapping('PIH','1293');
set @symptom_absent = concept_from_mapping('PIH','1734');


DROP TEMPORARY TABLE IF EXISTS temp_consult;
CREATE TEMPORARY TABLE temp_consult
(
patient_id                            int(11),       
person_uuid                           char(38),      
emr_id                                varchar(50),   
encounter_id                          int(11),       
encounter_uuid                        char(38),      
encounter_type                        varchar(255),  
encounter_date                        datetime,      
encounter_location                    varchar(255),  
date_entered                          datetime,      
user_entered                          varchar(255),  
creator                               int(11),       
date_changed                          datetime,      
provider                              varchar(255),  
visit_id                              int(11),       
age_at_encounter                      double,
diabetes                              bit,           
asthma                                bit,           
malnutrition                          bit,           
epilepsy                              bit,           
hypertension                          bit,           
prenatal_care                         bit,           
mental_health                         bit,           
asthma_cough                          bit,           
asthma_waking                         bit,           
asthma_medicate                       bit,           
asthma_activity                       bit,           
glucose                               double,        
fasting                               bit,           
hba1c                                 double,        
proteinuria_diabetes                  int,           
abdominal_circumference               double,        
foot_exam                             varchar(255),  
hypoglycemia_symptoms                 bit,            
alcohol                               varchar(255),  
tobacco                               varchar(255),  
total_cholesterol                     double,        
hdl                                   double,        
ldl                                   double,        
hearts                                bit,           
hearts_change_treatment               bit,           
hearts_cardiovascular_risk            double,        
epilepsy_attacks_before               double,        
epilepsy_attacks_last_4weeks          double,        
planned_pregnancy                     bit,           
unplanned_cause_contraceptive_failure bit,           
unplanned_cause_violence              bit,           
pregnancy_wanted                      bit,           
lmp                                   date,          
gestational_age                       double,        
delivery_date_estimated               date,          
pregnancies                           int,           
births                                int,           
cesarians                             int,           
miscarriages                          int,           
stillbirths                           int,           
ultrasound_report                     text,          
hiv_test_prenatal                     varchar(255),  
vdrl_test                             varchar(255),  
hemoglobin                            double,        
proteinuria_prenatal                  double,        
blood_type                            varchar(255),  
vaccine_dtp                           bit,           
glucose_tolerance_curve               varchar(255),  
delivery_plan                         text,          
phq9                                  int,           
gad7                                  int,           
physical_exam                         text,          
tb_suspected                          bit,           
tb_test                               varchar(255),  
hiv_suspected                         bit,           
hiv_test                              varchar(255),  
covid_suspected                       bit,           
covid_test                            varchar(255),  
analysis                              text,    
diagnoses                             text,
primary_dx_obs_group_id               int(11),       
primary_diagnosis                     varchar(255),  
secondary_diagnosis                   varchar(1200), 
clinical_indication                   text,           
ultrasound_type                       varchar(255),  
ultrasound_measurement_used           varchar(255),  
ultrasound_gestational_age            double,        
delivery_date_ultrasound              date,          
fetal_weight                          double,        
diagnosis_change_ultrasound           bit,           
birth_control_pills                   bit,           
1month_injection                      bit,           
2month_injection                      bit,           
3month_injection                      bit,           
implant                               bit,           
birth_control_patch                   bit,           
emergency_birth_control               bit,           
iud_copper                            bit,           
iud_mirena                            bit,           
condoms                               bit,           
mifepristone                          bit,           
misoprostol                           bit,           
iron_dextran                          bit,           
next_visit_date                       date,          
prueba_sifilis                        varchar(20),   
prueba_hepb                           varchar(20),   
prueba_clamidia                       varchar(20),   
prueba_gonorrea                       varchar(20),   
prueba_hepc                           varchar(20),   
comentario_ultrasonido                text,          
PHQ9_q1                               int,           
PHQ9_q2                               int,           
PHQ9_q3                               int,           
PHQ9_q4                               int,           
PHQ9_q5                               int,           
PHQ9_q6                               int,           
PHQ9_q7                               int,           
PHQ9_q8                               int,           
PHQ9_q9                               int,           
PHQ9_score                            int,           
GAD7_q1                               int,           
GAD7_q2                               int,           
GAD7_q3                               int,           
GAD7_q4                               int,           
GAD7_q5                               int,           
GAD7_q6                               int,           
GAD7_q7                               int,           
GAD7_score                            int,           
analysis_notes                        varchar(2000), 
mh_program_outcome_group_obs_id       int(11),
mh_program_outcome                    varchar(30),   
psychosis                             boolean,       
mood_disorder                         boolean,       
anxiety                               boolean,       
adaptive_disorders                    boolean,       
dissociative_disorders                boolean,       
psychosomatic_disorders               boolean,       
eating_disorders                      boolean,       
personality_disorders                 boolean,       
conduct_disorders                     boolean,       
suicidal_ideation                     boolean,       
grief                                 boolean,       
Treatment_plan                        varchar(5000), 
lab_tests_ordered                     text,          
visit_reason                          varchar(255),  
visit_date                            datetime,      
index_asc                             int(11),       
index_desc                            int(11)        
);

INSERT INTO temp_consult(patient_id, encounter_id, encounter_uuid, encounter_date, date_entered,date_changed, creator, encounter_location, encounter_type, visit_id)
SELECT e.patient_id, e.encounter_id,  e.uuid, e.encounter_datetime, e.date_created, e.date_changed, e.creator, l.name, et.name, e.visit_id
FROM encounter e
LEFT JOIN location l ON l.location_id = e.location_id
LEFT JOIN encounter_type et ON et.encounter_type_id = e.encounter_type
WHERE e.voided = 0 AND e.encounter_type IN (@consultEncTypeId)
;

create index tc_ci1 on temp_consult(patient_id);
create index tc_ci2 on temp_consult(encounter_id);
create index tc_ci3 on temp_consult(patient_id, encounter_id);
create index tc_ci4 on temp_consult(visit_id);
create index tc_ci5 on temp_consult(creator);

update temp_consult t
inner join person p on p.person_id = t.patient_id
set t.person_uuid = p.uuid,
	t.age_at_encounter = TIMESTAMPDIFF(YEAR, p.birthdate, t.encounter_date);

-- emr_id and user entered, looked up once per patient and per user (P6)
drop temporary table if exists temp_identifiers;
create temporary table temp_identifiers (patient_id int(11), emr_id varchar(50));
insert into temp_identifiers (patient_id)
select distinct patient_id from temp_consult;
create index temp_identifiers_p on temp_identifiers(patient_id);
-- each patient's preferred, then latest created, non-voided EMR id, as patient_identifier() picks it, from an
-- indexed copy of the identifiers rather than a lookup per patient (P6)
select patient_identifier_type_id into @identifier_type from patient_identifier_type pit where uuid = '506add39-794f-11e8-9bcd-74e5f916c5ec';
drop temporary table if exists temp_emr_ids;
create temporary table temp_emr_ids (index (patient_id, preferred, date_created, patient_identifier_id))
select i.patient_id, i.preferred, i.date_created, i.patient_identifier_id, i.identifier
from patient_identifier i
inner join (select distinct patient_id from temp_identifiers) p on p.patient_id = i.patient_id
where i.identifier_type = @identifier_type and i.voided = 0;
update temp_identifiers t
set t.emr_id = (select i.identifier from temp_emr_ids i where i.patient_id = t.patient_id
	order by i.preferred desc, i.date_created desc, i.patient_identifier_id desc limit 1);

update temp_consult t
inner join temp_identifiers ti on ti.patient_id = t.patient_id
set t.emr_id = ti.emr_id;

drop temporary table if exists temp_creators;
create temporary table temp_creators (creator int(11), user_entered varchar(255));
insert into temp_creators (creator)
select distinct creator from temp_consult;
create index temp_creators_c on temp_creators(creator);
-- user entered as person_name_of_user() gives it (given and family name of the user's non-voided name, preferred
-- first, then the latest created), from an indexed copy of the users' names rather than a lookup per user (P6)
drop temporary table if exists temp_user_names;
create temporary table temp_user_names (index (user_id, preferred, date_created, person_name_id))
select u.user_id, pn.preferred, pn.date_created, pn.person_name_id, concat(pn.given_name, ' ', pn.family_name) person_name
from person_name pn
inner join users u on u.person_id = pn.person_id
inner join (select distinct creator from temp_creators) c on c.creator = u.user_id
where pn.voided = 0;
update temp_creators t
set t.user_entered = (select n.person_name from temp_user_names n where n.user_id = t.creator
	order by n.preferred desc, n.date_created desc, n.person_name_id desc limit 1);

update temp_consult t
inner join temp_creators tc on tc.creator = t.creator
set t.user_entered = tc.user_entered;

-- provider, as provider(): the first encounter provider (by encounter_provider_id) whose person has a name,
-- and that person's first name (by person_name_id)
drop temporary table if exists temp_provider_names;
create temporary table temp_provider_names (provider_id int(11), person_name_id int(11));
insert into temp_provider_names (provider_id)
select distinct ep.provider_id
from encounter_provider ep
inner join temp_consult t on t.encounter_id = ep.encounter_id
where ep.voided = 0;
create index temp_provider_names_p on temp_provider_names(provider_id);
-- each provider's first name in one grouped pass, not a subquery into person_name per provider (P6)
drop temporary table if exists temp_provider_first_name;
create temporary table temp_provider_first_name (index (provider_id))
select pv.provider_id, min(pn.person_name_id) person_name_id
from temp_provider_names n
inner join provider pv on pv.provider_id = n.provider_id
inner join person_name pn on pn.person_id = pv.person_id and pn.voided = 0
group by pv.provider_id;
update temp_provider_names n
inner join temp_provider_first_name f on f.provider_id = n.provider_id
set n.person_name_id = f.person_name_id;

drop temporary table if exists temp_encounter_provider;
create temporary table temp_encounter_provider
select ep.encounter_id, min(ep.encounter_provider_id) encounter_provider_id
from encounter_provider ep
inner join temp_consult t on t.encounter_id = ep.encounter_id
inner join temp_provider_names n on n.provider_id = ep.provider_id and n.person_name_id is not null
where ep.voided = 0
group by ep.encounter_id;
create index temp_encounter_provider_e on temp_encounter_provider(encounter_id);

update temp_consult t
inner join temp_encounter_provider tep on tep.encounter_id = t.encounter_id
inner join encounter_provider ep on ep.encounter_provider_id = tep.encounter_provider_id
inner join temp_provider_names n on n.provider_id = ep.provider_id
inner join person_name pn on pn.person_name_id = n.person_name_id
set t.provider = CONCAT(pn.given_name, ' ', pn.family_name);

drop temporary table if exists temp_obs;
create temporary table temp_obs 
select o.obs_id, o.voided ,o.obs_group_id , o.encounter_id, o.person_id, o.concept_id, o.value_coded, o.value_numeric, o.value_text,o.value_datetime, o.value_drug , o.comments, o.date_created ,o.obs_datetime  
from obs o
inner join temp_consult t on t.encounter_id = o.encounter_id
where o.voided = 0;

-- create index to_encounter_id on temp_obs(encounter_id);
-- create index to_concept_id on temp_obs(concept_id);
create index to_ci1 on temp_obs(encounter_id, concept_id);
create index to_ci2 on temp_obs(encounter_id, value_coded);
create index to_ci3 on temp_obs(encounter_id, concept_id,value_coded);
create index to_ci4 on temp_obs(obs_group_id, concept_id,value_coded);
create index to_ci5 on temp_obs(person_id, concept_id,value_coded);
create index to_ci6 on temp_obs(obs_id);

update temp_consult t
inner join visit v on v.visit_id = t.visit_id and v.voided = 0
set t.visit_date = date(v.date_started);

-- program indicators
select p.program_id into @diabetesProgId from program p where uuid = '3f038507-f4bc-4877-ade0-96ce170fc8eb';
select p.program_id into @hypertensionProgId from program p where uuid = '6959057e-9a5c-40ba-a878-292ba4fc35bc';
select p.program_id into @mentalHealthProgId from program p where uuid = '0e69c3ab-1ccb-430b-b0db-b9760319230f';
select p.program_id into @asthmaProgId from program p where uuid = '2639449c-8764-4003-be5f-dba522b4b680';
select p.program_id into @malnutritionProgId from program p where uuid = '61e38de2-44f2-470e-99da-3e97e93d388f';
select p.program_id into @epilepsyProgId from program p where uuid = '69e6a46d-674e-4281-99a0-4004f293ee57';
select p.program_id into @ancProgId from program p where uuid = 'd830a5c1-30a2-4943-93a0-f918772496ec';
select p.program_id into @heartsProgId from program p where uuid = '6cceab45-756f-427b-b2da-0e469d4a87e0';

-- 0 unless an enrollment matches below: the inner joins never reach the 0 of if(... is null, 0, 1)
update temp_consult set diabetes = 0, hypertension = 0, asthma = 0, mental_health = 0, epilepsy = 0,
	prenatal_care = 0, malnutrition = 0, hearts = 0;

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @diabetesProgId 
set diabetes = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @hypertensionProgId 
set hypertension = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @asthmaProgId 
set asthma = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @mentalHealthProgId 
set mental_health = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @epilepsyProgId 
set epilepsy = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @ancProgId 
set prenatal_care = if(pp.patient_program_id is null, 0,1);

update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @malnutritionProgId 
set malnutrition = if(pp.patient_program_id is null, 0,1);

-- obs columns below: the encounter's latest entered obs (highest obs_id) of the question (P10)
drop temporary table if exists temp_obs_latest;
create temporary table temp_obs_latest
select encounter_id, concept_id, max(obs_id) obs_id
from temp_obs
group by encounter_id, concept_id;
create index temp_obs_latest_ec on temp_obs_latest(encounter_id, concept_id);

-- asthma symptoms: the latest entered obs answered with the symptom
set @pih_11731 = concept_from_mapping('PIH','11731');
drop temporary table if exists temp_asthma_waking;
create temporary table temp_asthma_waking
select encounter_id, max(obs_id) obs_id
from temp_obs
where value_coded = @pih_11731
group by encounter_id;
create index temp_asthma_waking_e on temp_asthma_waking(encounter_id);

update temp_consult t 
inner join temp_asthma_waking l on l.encounter_id = t.encounter_id
inner join temp_obs o on o.obs_id = l.obs_id
set asthma_waking = if(o.concept_id = @symptom_present,1,if(o.concept_id = @symptom_absent,0,null));

-- this cough question is captured by either of these concepts but not both, 
-- depending on whether the patient is <5 yrs or older
set @cough_under5 = concept_from_mapping('PIH','11803');
set @cough_over5 = concept_from_mapping('PIH','11804');
-- the latest entered of the two
drop temporary table if exists temp_cough;
create temporary table temp_cough
select encounter_id, max(obs_id) obs_id
from temp_obs
where concept_id in (@cough_under5, @cough_over5)
group by encounter_id;
create index temp_cough_e on temp_cough(encounter_id);

update temp_consult t 
inner join temp_cough l on l.encounter_id = t.encounter_id
inner join temp_obs o on o.obs_id = l.obs_id
set asthma_cough = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_11724 = concept_from_mapping('PIH','11724');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11724
inner join temp_obs o on o.obs_id = l.obs_id
set asthma_medicate = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_11925 = concept_from_mapping('PIH','11925');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11925
inner join temp_obs o on o.obs_id = l.obs_id
set asthma_activity = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

-- diabetes symptoms

set @pih_887 = concept_from_mapping('PIH','887');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_887
inner join temp_obs o on o.obs_id = l.obs_id
set glucose = o.value_numeric;

set @pih_7460 = concept_from_mapping('PIH','7460');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7460
inner join temp_obs o on o.obs_id = l.obs_id
set hba1c = o.value_numeric;

set @pih_10542 = concept_from_mapping('PIH','10542');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_10542
inner join temp_obs o on o.obs_id = l.obs_id
set abdominal_circumference = o.value_numeric;

set @pih_849 = concept_from_mapping('PIH','849');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_849
inner join temp_obs o on o.obs_id = l.obs_id
set proteinuria_diabetes = o.value_numeric;

set @pih_6689 = concept_from_mapping('PIH','6689');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_6689
inner join temp_obs o on o.obs_id = l.obs_id
set t.fasting = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null)); 

set @pih_11732 = concept_from_mapping('PIH','11732');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11732
inner join temp_obs o on o.obs_id = l.obs_id
set foot_exam = concept_name(o.value_coded,@locale);

set @pih_7412 = concept_from_mapping('PIH','7412');
set @pih_1065 = concept_from_mapping('PIH','1065');
update temp_consult set hypoglycemia_symptoms = 0;
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id
	and concept_id = @pih_7412 
	and value_coded = @pih_1065
set t.hypoglycemia_symptoms = if(o.obs_id is null, 0,1);

set @pih_1552 = concept_from_mapping('PIH','1552');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1552
inner join temp_obs o on o.obs_id = l.obs_id
set alcohol = concept_name(o.value_coded,@locale);

set @pih_2545 = concept_from_mapping('PIH','2545');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_2545
inner join temp_obs o on o.obs_id = l.obs_id
set tobacco = concept_name(o.value_coded,@locale);

-- hypertension fields
set @pih_1006 = concept_from_mapping('PIH','1006');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1006
inner join temp_obs o on o.obs_id = l.obs_id
set total_cholesterol =o.value_numeric;

set @pih_1007 = concept_from_mapping('PIH','1007');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1007
inner join temp_obs o on o.obs_id = l.obs_id
set hdl =o.value_numeric;

set @pih_1008 = concept_from_mapping('PIH','1008');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1008
inner join temp_obs o on o.obs_id = l.obs_id
set ldl =o.value_numeric;

-- hearts fields
update temp_consult t
inner join patient_program pp on pp.patient_id  = t.patient_id
	and date(t.encounter_date) >= date(pp.date_enrolled) and (date(t.encounter_date) <= date(pp.date_completed) or pp.date_completed is null) and pp.voided = 0 
	and pp.program_id = @heartsProgId 
set hearts = if(pp.patient_program_id is null, 0,1);

set @pih_13705 = concept_from_mapping('PIH','13705');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13705
inner join temp_obs o on o.obs_id = l.obs_id
set hearts_change_treatment = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null)); 

set @pih_13703 = concept_from_mapping('PIH','13703');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13703
inner join temp_obs o on o.obs_id = l.obs_id
set hearts_cardiovascular_risk =o.value_numeric;

-- epilepsy fields
set @pih_6798 = concept_from_mapping('PIH','6798');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_6798
inner join temp_obs o on o.obs_id = l.obs_id
set epilepsy_attacks_before =o.value_numeric;

set @pih_6797 = concept_from_mapping('PIH','6797');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_6797
inner join temp_obs o on o.obs_id = l.obs_id
set epilepsy_attacks_last_4weeks =o.value_numeric;

-- prenatal care
set @pih_13732 = concept_from_mapping('PIH','13732');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13732
inner join temp_obs o on o.obs_id = l.obs_id
set planned_pregnancy = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_13730 = concept_from_mapping('PIH','13730');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13730
inner join temp_obs o on o.obs_id = l.obs_id
set unplanned_cause_contraceptive_failure = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_11049 = concept_from_mapping('PIH','11049');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11049
inner join temp_obs o on o.obs_id = l.obs_id
set unplanned_cause_violence = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_13732 = concept_from_mapping('PIH','13732');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13732
inner join temp_obs o on o.obs_id = l.obs_id
set planned_pregnancy = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_13731 = concept_from_mapping('PIH','13731');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13731
inner join temp_obs o on o.obs_id = l.obs_id
set pregnancy_wanted = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_968 = concept_from_mapping('PIH','968');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_968
inner join temp_obs o on o.obs_id = l.obs_id
set lmp =o.value_datetime;

update temp_consult t 
set delivery_date_estimated = DATE_ADD(t.lmp, INTERVAL 280 DAY);

update temp_consult t 
set gestational_age = DATEDIFF(encounter_date,lmp)/7; 

set @pih_5624 = concept_from_mapping('PIH','5624');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_5624
inner join temp_obs o on o.obs_id = l.obs_id
set pregnancies =o.value_numeric;

set @pih_1053 = concept_from_mapping('PIH','1053');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1053
inner join temp_obs o on o.obs_id = l.obs_id
set births =o.value_numeric;

set @pih_7011 = concept_from_mapping('PIH','7011');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7011
inner join temp_obs o on o.obs_id = l.obs_id
set cesarians =o.value_numeric;

set @pih_13733 = concept_from_mapping('PIH','13733');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13733
inner join temp_obs o on o.obs_id = l.obs_id
set miscarriages =o.value_numeric;

set @pih_13734 = concept_from_mapping('PIH','13734');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13734
inner join temp_obs o on o.obs_id = l.obs_id
set stillbirths =o.value_numeric;

set @pih_7018 = concept_from_mapping('PIH','7018');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7018
inner join temp_obs o on o.obs_id = l.obs_id
set ultrasound_report =o.value_text;

set @pih_1040 = concept_from_mapping('PIH','1040');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1040
inner join temp_obs o on o.obs_id = l.obs_id
set hiv_test_prenatal = concept_name(o.value_coded,@locale);

set @pih_299 = concept_from_mapping('PIH','299');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_299
inner join temp_obs o on o.obs_id = l.obs_id
set vdrl_test = concept_name(o.value_coded,@locale);

set @pih_21 = concept_from_mapping('PIH','21');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_21
inner join temp_obs o on o.obs_id = l.obs_id
set hemoglobin =o.value_numeric;

set @pih_849 = concept_from_mapping('PIH','849');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_849
inner join temp_obs o on o.obs_id = l.obs_id
set proteinuria_prenatal =o.value_numeric;

set @pih_300 = concept_from_mapping('PIH','300');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_300
inner join temp_obs o on o.obs_id = l.obs_id
set blood_type = concept_name(o.value_coded,@locale);

set @pih_10156 = concept_from_mapping('PIH','10156');
set @pih_781 = concept_from_mapping('PIH','781');
update temp_consult set vaccine_dtp = 0;
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id
	and concept_id = @pih_10156 
	and value_coded = @pih_781
set t.vaccine_dtp = if(o.obs_id is null, 0,1);

set @pih_12051 = concept_from_mapping('PIH','12051');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_12051
inner join temp_obs o on o.obs_id = l.obs_id
set glucose_tolerance_curve = concept_name(o.value_coded,@locale);

set @pih_11968 = concept_from_mapping('PIH','11968');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11968
inner join temp_obs o on o.obs_id = l.obs_id
set delivery_plan =o.value_text;

-- mental health
set @pih_11586 = concept_from_mapping('PIH','11586');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11586
inner join temp_obs o on o.obs_id = l.obs_id
set phq9 =o.value_numeric;

set @pih_11733 = concept_from_mapping('PIH','11733');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_11733
inner join temp_obs o on o.obs_id = l.obs_id
set gad7 =o.value_numeric;

-- physical exam
set @pih_1336 = concept_from_mapping('PIH','1336');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1336
inner join temp_obs o on o.obs_id = l.obs_id
set physical_exam =o.value_text;

-- infectious disease
set @pih_13519 = concept_from_mapping('PIH','13519');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13519
inner join temp_obs o on o.obs_id = l.obs_id
set tb_suspected = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_3046 = concept_from_mapping('PIH','3046');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_3046
inner join temp_obs o on o.obs_id = l.obs_id
set tb_test = concept_name(o.value_coded,@locale);

set @pih_13518 = concept_from_mapping('PIH','13518');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13518
inner join temp_obs o on o.obs_id = l.obs_id
set hiv_suspected = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @pih_2169 = concept_from_mapping('PIH','2169');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_2169
inner join temp_obs o on o.obs_id = l.obs_id
set hiv_test = concept_name(o.value_coded,@locale);

set @pih_13520 = concept_from_mapping('PIH','13520');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_13520
inner join temp_obs o on o.obs_id = l.obs_id
set covid_suspected = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

set @covid_test_1 = concept_from_mapping('PIH','12824');
set @covid_test_2 = concept_from_mapping('PIH','12829');
set @covid_test_3 = concept_from_mapping('PIH','12821');
-- the latest entered covid test result of the encounter
drop temporary table if exists temp_covid_test;
create temporary table temp_covid_test
select encounter_id, max(obs_id) obs_id
from temp_obs
where concept_id in (@covid_test_1, @covid_test_2, @covid_test_3)
group by encounter_id;
create index temp_covid_test_ei on temp_covid_test(encounter_id);

update temp_consult t
inner join temp_covid_test c on c.encounter_id = t.encounter_id
inner join obs o on o.obs_id = c.obs_id
set covid_test = concept_name(o.value_coded,@locale);
	
	-- analysis section
set @pih_1364 = concept_from_mapping('PIH','1364');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_1364
inner join temp_obs o on o.obs_id = l.obs_id
set analysis =o.value_text;

set @pih_10534 = concept_from_mapping('PIH','10534');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_10534
inner join temp_obs o on o.obs_id = l.obs_id
set clinical_indication =o.value_text;

set @dx = concept_from_mapping('PIH','3064');
-- diagnoses as obs_value_coded_list_from_temp_using_concept_id() listed them (distinct names, sorted, ' | '), in
-- one grouped pass (P6)
drop temporary table if exists temp_consult_dx_list;
create temporary table temp_consult_dx_list (index (encounter_id))
select encounter_id, group_concat(distinct concept_name(value_coded, @locale) order by concept_name(value_coded, @locale) separator ' | ') names
from temp_obs
where voided = 0 and concept_id = @dx
group by encounter_id;
update temp_consult t inner join temp_consult_dx_list d on d.encounter_id = t.encounter_id set t.diagnoses = d.names;

-- one primary diagnosis group per encounter: the latest entered (highest obs_group_id)
set @dx_order = concept_from_mapping('PIH','7537');
set @primary_dx = concept_from_mapping('PIH','7534');
drop temporary table if exists temp_primary_dx_group;
create temporary table temp_primary_dx_group
select encounter_id, max(obs_group_id) obs_group_id
from temp_obs
where concept_id = @dx_order and value_coded = @primary_dx and obs_group_id is not null
group by encounter_id;
create index temp_primary_dx_group_e on temp_primary_dx_group(encounter_id);

update temp_consult t 
inner join temp_primary_dx_group g on g.encounter_id = t.encounter_id
set primary_dx_obs_group_id = g.obs_group_id;
create index tc_ci6 on temp_consult(primary_dx_obs_group_id);

-- group members: the group's latest entered obs (highest obs_id) of the question (P10)
drop temporary table if exists temp_obs_group_latest;
create temporary table temp_obs_group_latest
select obs_group_id, concept_id, max(obs_id) obs_id
from temp_obs
where obs_group_id is not null
group by obs_group_id, concept_id;
create index temp_obs_group_latest_gc on temp_obs_group_latest(obs_group_id, concept_id);

set @pih_3064 = concept_from_mapping('PIH','3064');
update temp_consult t
inner join temp_obs_group_latest l on l.obs_group_id = t.primary_dx_obs_group_id and l.concept_id = @pih_3064
inner join temp_obs o on o.obs_id = l.obs_id
set primary_diagnosis = concept_name(o.value_coded,@locale);

-- every diagnosis not in the primary group, including those of encounters with no primary group
-- and those with no group (<> alone is never true when either group is NULL)
set @pih_3064 = concept_from_mapping('PIH','3064');
update temp_consult t
set secondary_diagnosis = 
(select GROUP_CONCAT(concept_name(o2.value_coded,@locale) ORDER BY o2.obs_id)
from temp_obs o2 
	where o2.encounter_id = t.encounter_id AND 
	o2.concept_id = @pih_3064 AND
	(t.primary_dx_obs_group_id is null or o2.obs_group_id is null or o2.obs_group_id <> t.primary_dx_obs_group_id)
);

set @pih_5096 = concept_from_mapping('PIH','5096');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_5096
inner join temp_obs o on o.obs_id = l.obs_id
set next_visit_date =o.value_datetime;

-- obstetric
set @pih_14068 = concept_from_mapping('PIH','14068');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_14068
inner join temp_obs o on o.obs_id = l.obs_id
set ultrasound_type = concept_name(o.value_coded,@locale);

set @pih_14085 = concept_from_mapping('PIH','14085');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_14085
inner join temp_obs o on o.obs_id = l.obs_id
set ultrasound_measurement_used = concept_name(o.value_coded,@locale);

set @pih_14086 = concept_from_mapping('PIH','14086');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_14086
inner join temp_obs o on o.obs_id = l.obs_id
set ultrasound_gestational_age =o.value_numeric;

set @pih_14084 = concept_from_mapping('PIH','14084');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_14084
inner join temp_obs o on o.obs_id = l.obs_id
set fetal_weight =o.value_numeric;

set @pih_5596 = concept_from_mapping('PIH','5596');
update temp_consult t
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_5596
inner join temp_obs o on o.obs_id = l.obs_id
set delivery_date_ultrasound =o.value_datetime;

set @pih_14091 = concept_from_mapping('PIH','14091');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_14091
inner join temp_obs o on o.obs_id = l.obs_id
set diagnosis_change_ultrasound = if(o.value_coded = @yes,1,if(o.value_coded = @no,0,null));

-- medication columns: 0 unless the encounter has the drug (the inner joins below never set 0)
update temp_consult set birth_control_pills = 0, 1month_injection = 0, 2month_injection = 0, 3month_injection = 0,
	implant = 0, birth_control_patch = 0, emergency_birth_control = 0, iud_copper = 0, iud_mirena = 0, condoms = 0,
	mifepristone = 0, misoprostol = 0, iron_dextran = 0;

select drug_id into @ces_levonorgestrel_etinilestradiol from drug  where uuid = 'e24bfc91-043e-4bc7-81df-64af00ee8193';
select drug_id into @ssa_levonorgestrel03mg  from drug  where uuid = '2f97e964-3fbc-4da6-a619-d7ad5c95e391';
select drug_id into @ssa_levonorgestrel_etinilestradiol01 from drug  where uuid = '1f003a43-d738-4c7d-ab87-8239db9e50fe';
select drug_id into @ssa_levonorgestrel_etinilestradiol02 from drug  where uuid = '81a9ed8d-6ae8-408f-a96d-a4a295d20e15';
select drug_id into @desogestrel_etinilestradiol01 from drug  where uuid = '54f1a7c3-a18f-469c-8172-f630cb1d3ba1';
select drug_id into @desogestrel_etinilestradiol02 from drug  where uuid = '172f7d64-c03c-452a-b1c4-8f6da5696cec';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug in (@ces_levonorgestrel_etinilestradiol,
					@ssa_levonorgestrel03mg,
					@ssa_levonorgestrel_etinilestradiol01,
					@ssa_levonorgestrel_etinilestradiol02,
					@desogestrel_etinilestradiol01,
					@desogestrel_etinilestradiol02)
set birth_control_pills = if(o.obs_id is null,0,1);					

select drug_id into @ces_algestona_estradiol  from drug  where uuid = '5b429d13-1296-40e6-a309-09387935eb0d';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ces_algestona_estradiol
set 1month_injection = if(o.obs_id is null,0,1);	

select drug_id into @ces_noretisterona  from drug  where uuid = '64c2da40-ce90-4574-aab4-dfd1d189e797';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ces_noretisterona
set 2month_injection = if(o.obs_id is null,0,1);	

select drug_id into @ces_medroxyprogesterona   from drug  where uuid = '82e2b78d-4418-4a13-be61-f3152276cd74';
select drug_id into @ssa_medroxyprogesterona   from drug  where uuid = '9c80b0cb-72ea-40be-a896-b20d579c509c';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug in (@ces_medroxyprogesterona,
					@ssa_medroxyprogesterona)
set 3month_injection = if(o.obs_id is null,0,1);	

select drug_id into @ces_implante_anticonceptivo   from drug  where uuid = 'b2311114-eed2-4c66-aea7-a3658e8c1dd0';
select drug_id into @ssa_etonogestrel   from drug  where uuid = '77db3a71-f333-4122-82b0-46af04d379b9';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug in (@ces_implante_anticonceptivo,
					@ssa_etonogestrel)
set implant = if(o.obs_id is null,0,1);	

set @pih_12265 = concept_from_mapping('PIH','12265');
set @pih_703 = concept_from_mapping('PIH','703');
set @pih_664 = concept_from_mapping('PIH','664');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_12265
inner join temp_obs o on o.obs_id = l.obs_id
set prueba_sifilis = CASE WHEN value_coded=@pih_703 THEN 'positivo' 
						  WHEN value_coded=@pih_664 THEN 'negativo'
						 ELSE NULL END;	
set @pih_7451 = concept_from_mapping('PIH','7451');
set @pih_703 = concept_from_mapping('PIH','703');
set @pih_664 = concept_from_mapping('PIH','664');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7451
inner join temp_obs o on o.obs_id = l.obs_id
set prueba_hepb = CASE WHEN value_coded=@pih_703 THEN 'positivo' 
						  WHEN value_coded=@pih_664 THEN 'negativo'
						 ELSE NULL END;	
set @pih_12335 = concept_from_mapping('PIH','12335');
set @pih_703 = concept_from_mapping('PIH','703');
set @pih_664 = concept_from_mapping('PIH','664');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_12335
inner join temp_obs o on o.obs_id = l.obs_id
set prueba_clamidia = CASE WHEN value_coded=@pih_703 THEN 'positivo' 
						  WHEN value_coded=@pih_664 THEN 'negativo'
						 ELSE NULL END;							
set @pih_12334 = concept_from_mapping('PIH','12334');
set @pih_703 = concept_from_mapping('PIH','703');
set @pih_664 = concept_from_mapping('PIH','664');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_12334
inner join temp_obs o on o.obs_id = l.obs_id
set prueba_gonorrea = CASE WHEN value_coded=@pih_703 THEN 'positivo' 
						  WHEN value_coded=@pih_664 THEN 'negativo'
						 ELSE NULL END;	
set @pih_7452 = concept_from_mapping('PIH','7452');
set @pih_703 = concept_from_mapping('PIH','703');
set @pih_664 = concept_from_mapping('PIH','664');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7452
inner join temp_obs o on o.obs_id = l.obs_id
set prueba_hepc = CASE WHEN value_coded=@pih_703 THEN 'positivo' 
						  WHEN value_coded=@pih_664 THEN 'negativo'
						 ELSE NULL END;	
set @pih_7018 = concept_from_mapping('PIH','7018');
update temp_consult t 
inner join temp_obs_latest l on l.encounter_id = t.encounter_id and l.concept_id = @pih_7018
inner join temp_obs o on o.obs_id = l.obs_id
set comentario_ultrasonido = value_text;								
	
select drug_id into @ssa_norelgestromina from drug  where uuid = '953f26a9-56a3-472e-9e16-68785aec6076';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ssa_norelgestromina
set birth_control_patch = if(o.obs_id is null,0,1);	

select drug_id into @ssa_levonorgestrel_75  from drug  where uuid = 'c72e7ed6-c179-481e-9873-812e20aee1fa';
select drug_id into @ces_levonorgestrel from drug  where uuid = '9ebb0696-073c-47d6-835d-fc3b2a19b02a';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug in (@ssa_levonorgestrel_75,
					@ces_levonorgestrel)
set emergency_birth_control = if(o.obs_id is null,0,1);	

select drug_id into @ces_diu_de_cobre from drug where uuid = '86dd0423-28a5-4752-996f-f3921b59cc18';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ces_diu_de_cobre
set iud_copper = if(o.obs_id is null,0,1);	

select drug_id into @ces_diu_de_hormona from drug  where uuid = 'f80bf96f-6291-4227-949a-f8b2cc3c773a';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ces_diu_de_hormona
set iud_mirena = if(o.obs_id is null,0,1);	

select drug_id into @ssa_condon_masculino from drug  where uuid = 'cf154c4a-632a-4a6b-abac-55216d046aed';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ssa_condon_masculino
set condoms = if(o.obs_id is null,0,1);

select drug_id into @ces_mifepristona from drug  where uuid = '90369966-65a8-433d-8daf-791faf0593db';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ces_mifepristona
set mifepristone = if(o.obs_id is null,0,1);

select drug_id into @ssa_misoprostol from drug  where uuid = '0b4c8973-7c6a-4096-b315-fa9878df17c6';
select drug_id into @ces_misoprostol from drug  where uuid = '2199a10e-5f56-44a4-87cb-38159f268dda';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug in (@ssa_misoprostol,
					@ces_misoprostol)
set misoprostol = if(o.obs_id is null,0,1);	

select drug_id into @ssa_hierro_dextran from drug  where uuid = '41cc9856-98a8-40f5-be89-0d129f5040b1';

set @pih_1282 = concept_from_mapping('PIH','1282');
update temp_consult t 
inner join temp_obs o on o.encounter_id = t.encounter_id AND 
	o.concept_id = @pih_1282 AND 
	value_drug = @ssa_hierro_dextran
set iron_dextran = if(o.obs_id is null,0,1);

-- ############# PHQ-9 & GAD-7  Questions #####################################

select concept_from_mapping('PIH','1090') into @never;
select concept_from_mapping('PIH','1603') into @somedays;
select concept_from_mapping('PIH','13660') into @morethanhalf;
select concept_from_mapping('PIH','1100') into @daily;

update temp_obs set value_numeric = 0 where value_coded = @never;
update temp_obs set value_numeric = 1 where value_coded = @somedays;
update temp_obs set value_numeric = 2 where value_coded = @morethanhalf;
update temp_obs set value_numeric = 3 where value_coded = @daily;

-- each question's answer as the obs_value_*_from_temp_using_concept_id() helpers picked it (per encounter and
-- question, the latest created, then the highest obs_id), in grouped passes over temp_obs rather than a lookup
-- function per row (P6)
drop temporary table if exists temp_consult_latest_created;
create temporary table temp_consult_latest_created (index (encounter_id, concept_id, date_created))
select encounter_id, concept_id, max(date_created) date_created
from temp_obs
where voided = 0
group by encounter_id, concept_id;

drop temporary table if exists temp_consult_latest_obs;
create temporary table temp_consult_latest_obs
select o.encounter_id, o.concept_id, max(o.obs_id) obs_id
from temp_obs o
inner join temp_consult_latest_created c on c.encounter_id = o.encounter_id and c.concept_id = o.concept_id and c.date_created = o.date_created
where o.voided = 0
group by o.encounter_id, o.concept_id;

drop temporary table if exists temp_consult_answers;
create temporary table temp_consult_answers (index (encounter_id, concept_id))
select l.encounter_id, l.concept_id, o.value_numeric, o.value_text
from temp_consult_latest_obs l
inner join temp_obs o on o.obs_id = l.obs_id;

set @PHQ9_q1 = concept_from_mapping('PIH','13661');
set @PHQ9_q2 = concept_from_mapping('PIH','13662');
set @PHQ9_q3 = concept_from_mapping('PIH','13663');
set @PHQ9_q4 = concept_from_mapping('PIH','13664');
set @PHQ9_q5 = concept_from_mapping('PIH','13665');
set @PHQ9_q6 = concept_from_mapping('PIH','13666');
set @PHQ9_q7 = concept_from_mapping('PIH','13667');
set @PHQ9_q8 = concept_from_mapping('PIH','13668');
set @PHQ9_q9 = concept_from_mapping('PIH','13669');
set @GAD7_q1 = concept_from_mapping('PIH','13671');
set @GAD7_q2 = concept_from_mapping('PIH','13672');
set @GAD7_q3 = concept_from_mapping('PIH','13673');
set @GAD7_q4 = concept_from_mapping('PIH','13674');
set @GAD7_q5 = concept_from_mapping('PIH','13675');
set @GAD7_q6 = concept_from_mapping('PIH','13676');
set @GAD7_q7 = concept_from_mapping('PIH','13677');
set @PHQ9_score = concept_from_mapping('PIH','11586');
set @GAD7_score = concept_from_mapping('PIH','11733');

update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q1 set t.PHQ9_q1 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q2 set t.PHQ9_q2 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q3 set t.PHQ9_q3 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q4 set t.PHQ9_q4 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q5 set t.PHQ9_q5 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q6 set t.PHQ9_q6 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q7 set t.PHQ9_q7 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q8 set t.PHQ9_q8 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_q9 set t.PHQ9_q9 = a.value_numeric;

update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q1 set t.GAD7_q1 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q2 set t.GAD7_q2 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q3 set t.GAD7_q3 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q4 set t.GAD7_q4 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q5 set t.GAD7_q5 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q6 set t.GAD7_q6 = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_q7 set t.GAD7_q7 = a.value_numeric;

update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @PHQ9_score set t.PHQ9_score = a.value_numeric;
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @GAD7_score set t.GAD7_score = a.value_numeric;

-- ------------- Indicators - psychosis -------------------------------------
set @dx = concept_from_mapping('PIH','3064');
set @schizophrenia = concept_from_mapping('PIH','467');
set @acutePsychosis = concept_from_mapping('PIH','9519');
set @psychosis = concept_from_mapping('PIH','219');
set @maniaNoPsychosis = concept_from_mapping('PIH','9520');
set @maniaWithPsychosis = concept_from_mapping('PIH','9518');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded IN 
	(@schizophrenia,
	@acutePsychosis,
	@psychosis,
	@maniaNoPsychosis,
	@maniaWithPsychosis)
set t.psychosis =1;	

-- ------------- Indicators - mood disorder -------------------------------------
set @bipolar = concept_from_mapping('PIH','7947');
set @depression = concept_from_mapping('PIH','207');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded IN 
	(@bipolar,
	@depression)
set t.mood_disorder =1;	

-- ------------- Indicators - anxiety -------------------------------------
set @panic = concept_from_mapping('PIH','9330');
set @anxietyDisorder = concept_from_mapping('PIH','9517');
set @anxiety = concept_from_mapping('PIH','2719');
set @ocd = concept_from_mapping('PIH','7513');
set @stress = concept_from_mapping('PIH','7950');
set @ptsd = concept_from_mapping('PIH','7197');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded IN 
	(@panic,
	@anxietyDisorder,
	@anxiety,
	@ocd,
	@stress,
	@ptsd)
set t.anxiety =1;	

-- ------------- Indicators - adaptive disorders -------------------------------------
set @adaptive_disorders = concept_from_mapping('PIH','14367');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @adaptive_disorders
set t.adaptive_disorders =1;	

-- ------------- Indicators - dissociative disorders -------------------------------------
set @dissociative_disorders = concept_from_mapping('PIH','7945');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @dissociative_disorders
set t.dissociative_disorders =1;	

-- ------------- Indicators - psychosomatic disorders -------------------------------------
set @psychosomatic_disorders = concept_from_mapping('PIH','7198');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @psychosomatic_disorders
set t.psychosomatic_disorders =1;

-- ------------- Indicators - eating disorders -------------------------------------
set @eating_disorders = concept_from_mapping('PIH','7944');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @eating_disorders
set t.eating_disorders =1;

-- ------------- Indicators - personality disorders -------------------------------------
set @personality_disorders = concept_from_mapping('PIH','7943');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @personality_disorders
set t.personality_disorders =1;

-- ------------- Indicators - conduct disorders -------------------------------------
set @conductDisorder = concept_from_mapping('PIH','7949');
set @attentionDeficit = concept_from_mapping('PIH','11862');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded IN 
	(@conductDisorder,
	@attentionDeficit)
set t.conduct_disorders =1;	

-- ------------- Indicators - suicidal -------------------------------------
set @suicidalThoughts = concept_from_mapping('PIH','10633');
set @attemptedSuicide = concept_from_mapping('PIH','7514');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded IN 
	(@suicidalThoughts,
	@attemptedSuicide)
set t.suicidal_ideation =1;

-- ------------- Indicators - grief -------------------------------------
set @grief = concept_from_mapping('PIH','6896');

update temp_consult t
inner join temp_obs o on o.person_id = t.patient_id
	and o.concept_id = @dx
	and o.value_coded = @grief
set t.grief =1;

-- mh program outcome
set @program = concept_from_mapping('PIH','13177');
set @mh = concept_from_mapping('PIH','11574');
-- the latest entered MH program group (highest obs_group_id)
drop temporary table if exists temp_mh_program_group;
create temporary table temp_mh_program_group
select encounter_id, max(obs_group_id) obs_group_id
from temp_obs
where concept_id = @program 
	and value_coded = @mh
group by encounter_id;
create index temp_mh_program_group_e on temp_mh_program_group(encounter_id);

update temp_consult t
inner join temp_mh_program_group g on g.encounter_id = t.encounter_id
set mh_program_outcome_group_obs_id = g.obs_group_id;
create index tc_ci7 on temp_consult(mh_program_outcome_group_obs_id);

set @program_outcome = concept_from_mapping('PIH','14310');

update temp_consult t
inner join temp_obs_group_latest l on l.obs_group_id = t.mh_program_outcome_group_obs_id
	and l.concept_id = @program_outcome 
inner join temp_obs o on o.obs_id = l.obs_id
set	mh_program_outcome = concept_name(o.value_coded, @locale);

-- lab tests ordered 
set @lab_test = concept_from_mapping('PIH','11762');
update temp_consult t inner join temp_consult_answers a on a.encounter_id = t.encounter_id and a.concept_id = @lab_test set t.lab_tests_ordered = a.value_text;

-- visit reason
set @visit_reason = concept_from_mapping('PIH','6189');
-- as obs_value_coded_list_from_temp_using_concept_id() listed them (distinct names, sorted, ' | '), in one grouped
-- pass (P6)
drop temporary table if exists temp_consult_visit_reasons;
create temporary table temp_consult_visit_reasons (index (encounter_id))
select encounter_id, group_concat(distinct concept_name(value_coded, 'en') order by concept_name(value_coded, 'en') separator ' | ') names
from temp_obs
where voided = 0 and concept_id = @visit_reason
group by encounter_id;
update temp_consult t inner join temp_consult_visit_reasons r on r.encounter_id = t.encounter_id set t.visit_Reason = r.names;

-- The ascending/descending indexes are calculated ordering on the dispense date
-- new temp tables are used to build them and then joined into the main temp table.

select 
	CONCAT(@partition,'-',emr_id) "emr_id",
	person_uuid,
	CONCAT(@partition,'-',visit_id) "visit_id",
	CONCAT(@partition,'-',encounter_id) "encounter_id",
	encounter_uuid,
	encounter_type,
	encounter_date,
	encounter_location,
	date_entered,
	user_entered,
	date_changed,
	visit_date,
	provider,
	visit_reason,
	age_at_encounter,
	diabetes,
	asthma,
	malnutrition,
	epilepsy,
	hypertension,
	prenatal_care,
	mental_health,
	asthma_cough,
	asthma_waking,
	asthma_medicate,
	asthma_activity,
	glucose,
	fasting,
	hba1c,
	proteinuria_diabetes,
	abdominal_circumference,
	foot_exam,
	hypoglycemia_symptoms,
	alcohol,
	tobacco,
	total_cholesterol,
	hdl,
	ldl,
	hearts,
	hearts_change_treatment,
	hearts_cardiovascular_risk,
	epilepsy_attacks_before,
	epilepsy_attacks_last_4weeks,
	planned_pregnancy,
	unplanned_cause_contraceptive_failure,
	unplanned_cause_violence,
	pregnancy_wanted,
	lmp,
	gestational_age,
	delivery_date_estimated,
	pregnancies,
	births,
	cesarians,
	miscarriages,
	stillbirths,
	ultrasound_report,
	hiv_test_prenatal,
	vdrl_test,
	hemoglobin,
	proteinuria_prenatal,
	blood_type,
	vaccine_dtp,
	glucose_tolerance_curve,
	delivery_plan,
	phq9,
	gad7,
	physical_exam,
	tb_suspected,
	tb_test,
	hiv_suspected,
	hiv_test,
	covid_suspected,
	covid_test,
	analysis,
	diagnoses,
	primary_diagnosis,
	secondary_diagnosis,
	clinical_indication,					
	ultrasound_type,
	ultrasound_measurement_used,
	ultrasound_gestational_age,
	delivery_date_ultrasound,
	fetal_weight,
	diagnosis_change_ultrasound,
	birth_control_pills,
	1month_injection,
	2month_injection,
	3month_injection,
	implant,
	birth_control_patch,
	emergency_birth_control,
	iud_copper,
	iud_mirena,
	condoms,
	mifepristone,
	misoprostol,
	iron_dextran,
	next_visit_date,
	prueba_sifilis,
	prueba_hepb,
	prueba_clamidia,
	prueba_gonorrea,
	prueba_hepc,
	comentario_ultrasonido,
	PHQ9_q1	,
	PHQ9_q2	,
	PHQ9_q3	,
	PHQ9_q4	,
	PHQ9_q5	,
	PHQ9_q6	,
	PHQ9_q7	,
	PHQ9_q8	,
	PHQ9_q9	,
	PHQ9_score ,
	GAD7_q1	,
	GAD7_q2	,
	GAD7_q3	,
	GAD7_q4	,
	GAD7_q5	,
	GAD7_q6	,
	GAD7_q7	,
	GAD7_score ,
	psychosis,
	mood_disorder,         
	anxiety,         
	adaptive_disorders,         
	dissociative_disorders,         
	psychosomatic_disorders,         
	eating_disorders,         
	personality_disorders,         
	conduct_disorders,         
	suicidal_ideation,         
	grief, 
	mh_program_outcome,
	lab_tests_ordered ,
	index_asc,
	index_desc
from temp_consult
;
