SET @partition = '${partitionNum}';

drop temporary table if exists salud_mental_encountero;
create temporary table salud_mental_encountero (
   patient_id int,
   person_uuid char(38),
   emr_id varchar(30),
   location varchar(30),
   age int,
   encounter_id int,
   encounter_uuid char(38),
   index_asc int,
   index_desc int,
   encounter_date date,
   date_changed date,
   data_entry_date date,
   data_entry_user_id int,
   data_entry_person varchar(30),
   visit_id int,
   mh_visit_date date,
   provider_name varchar(30),
   visit_Reason varchar(500),
   case_notes text,
   prenatal_care bit,
   estimated_delivery_date date,
   PHQ9_q1	int,
   PHQ9_q2	int,
   PHQ9_q3	int,
   PHQ9_q4	int,
   PHQ9_q5	int,
   PHQ9_q6	int,
   PHQ9_q7	int,
   PHQ9_q8	int,
   PHQ9_q9	int,
   PHQ9_score int,
   GAD7_q1	int,
   GAD7_q2	int,
   GAD7_q3	int,
   GAD7_q4	int,
   GAD7_q5	int,
   GAD7_q6	int,
   GAD7_q7	int,
   GAD7_score int,
   analysis_notes varchar(2000),
   visit_end_status varchar(30),
   diagnosis varchar(1000),
   diagnosis_en varchar(1000),
   primary_diagnosis varchar(1000),
   psychosis boolean,
   mood_disorder boolean,
   anxiety boolean,
   adaptive_disorders boolean,
   dissociative_disorders boolean,
   psychosomatic_disorders boolean,
   eating_disorders boolean,
   personality_disorders boolean,
   conduct_disorders boolean,
   suicidal_ideation boolean,
   grief boolean,
   Treatment_plan varchar(5000),
   lab_tests_ordered varchar(5000),
   medication_1_obs_group_id int,
   medication_1_name varchar(255),
   medication_1_units int,
   medication_1_instructions varchar(255),
   medication_2_obs_group_id int,
   medication_2_name varchar(255),
   medication_2_units int,
   medication_2_instructions varchar(255),
   medication_3_obs_group_id int,
   medication_3_name varchar(255),
   medication_3_units int,
   medication_3_instructions varchar(255),
   medication_4_obs_group_id int,
   medication_4_name varchar(255),
   medication_4_units int,
   medication_4_instructions varchar(255),
   medication_5_obs_group_id int,
   medication_5_name varchar(255),
   medication_5_units int,
   medication_5_instructions varchar(255),
   medication_6_obs_group_id int,
   medication_6_name varchar(255),
   medication_6_units int,
   medication_6_instructions varchar(255),
   medication_7_obs_group_id int,
   medication_7_name varchar(255),
   medication_7_units int,
   medication_7_instructions varchar(255),
   medication_8_obs_group_id int,
   medication_8_name varchar(255),
   medication_8_units int,
   medication_8_instructions varchar(255),
   medication_9_obs_group_id int,
   medication_9_name varchar(255),
   medication_9_units int,
   medication_9_instructions varchar(255),
   medication_10_obs_group_id int,
   medication_10_name varchar(255),
   medication_10_units int,
   medication_10_instructions varchar(255),
   next_appointment date
);

select concept_from_mapping('PIH','13661') into @phq1;
select concept_from_mapping('PIH','13662') into @phq2;
select concept_from_mapping('PIH','13663') into @phq3;
select concept_from_mapping('PIH','13664') into @phq4;
select concept_from_mapping('PIH','13665') into @phq5;
select concept_from_mapping('PIH','13666') into @phq6;
select concept_from_mapping('PIH','13667') into @phq7;
select concept_from_mapping('PIH','13668') into @phq8;
select concept_from_mapping('PIH','13669') into @phq9;
select concept_from_mapping('PIH','13671') into @gdq1;
select concept_from_mapping('PIH','13672') into @gdq2;
select concept_from_mapping('PIH','13673') into @gdq3;
select concept_from_mapping('PIH','13674') into @gdq4;
select concept_from_mapping('PIH','13675') into @gdq5;
select concept_from_mapping('PIH','13676') into @gdq6;
select concept_from_mapping('PIH','13677') into @gdq7;
select concept_from_mapping('PIH','11586') into @phqscore;
select concept_from_mapping('PIH','11733') into @gadscore;

-- Mental health encounters are defined as any encounters that contain obs for specific questions (phq and gdq)
-- Load up the mental health encounter table with the non-voided encounters that match this

insert into salud_mental_encountero (patient_id, person_uuid, encounter_id, encounter_uuid, encounter_date, visit_id, data_entry_user_id, data_entry_date, date_changed)
select distinct p.patient_id, n.uuid, e.encounter_id, e.uuid, date(e.encounter_datetime), e.visit_id, e.creator, date(e.date_created), date(e.date_changed)
from obs o
         inner join encounter e on o.encounter_id = e.encounter_id
         inner join patient p on e.patient_id = p.patient_id
         inner join person n on p.patient_id = n.person_id
where o.voided = 0 and e.voided = 0 and p.voided = 0 and n.voided = 0
  and o.concept_id in (
                       @phq1, @phq2, @phq3, @phq4, @phq5, @phq6, @phq7, @phq8, @phq9, @phqscore,
                       @gdq1, @gdq2, @gdq3, @gdq4, @gdq5, @gdq6, @gdq7, @gadscore
    )
;
create index salud_mental_encountero_ci1 on salud_mental_encountero(encounter_id);
create index salud_mental_encountero_ci2 on salud_mental_encountero(patient_id);
create index salud_mental_encountero_ci3 on salud_mental_encountero(data_entry_user_id);

-- emr_id, once per patient
drop temporary table if exists temp_identifiers;
create temporary table temp_identifiers (patient_id int(11), emr_id varchar(50));
insert into temp_identifiers (patient_id)
select distinct patient_id from salud_mental_encountero;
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

update salud_mental_encountero e
inner join temp_identifiers ti on ti.patient_id = e.patient_id
set e.emr_id = ti.emr_id;

-- location, age, visit date and user in one join, not a lookup function per row (P6)
update salud_mental_encountero t
inner join encounter e on e.encounter_id = t.encounter_id
left join person p on p.person_id = t.patient_id
left join location l on l.location_id = e.location_id
left join visit v on v.visit_id = e.visit_id and v.voided = 0
left join users u on u.user_id = t.data_entry_user_id
set t.location = l.name,
    t.age = TIMESTAMPDIFF(YEAR, p.birthdate, e.encounter_datetime),
    t.data_entry_person = ifnull(u.username, u.system_id),
    t.mh_visit_date = date(v.date_started),
    t.provider_name = ifnull(u.username, u.system_id);

-- Observation values.  We use a temporary table to first collect the obs relevant for these encounters for performance reasons

drop temporary table if exists temp_obs;
create temporary table temp_obs
select o.obs_id, o.voided, o.obs_group_id, o.encounter_id, o.person_id, o.concept_id, o.value_coded, o.value_numeric, o.value_text, o.value_datetime, o.value_drug, o.comments, o.date_created, o.obs_datetime
from obs o inner join salud_mental_encountero t on o.encounter_id = t.encounter_id
where o.voided = 0;

create index temp_obs_ci1 on temp_obs(encounter_id, concept_id);
create index temp_obs_ci2 on temp_obs(person_id, concept_id);
create index temp_obs_ci3 on temp_obs(date_created, obs_id);
create index temp_obs_ci4 on temp_obs(obs_group_id, concept_id);
create index temp_obs_ci5 on temp_obs(person_id, concept_id, obs_datetime);
create index temp_obs_oi on temp_obs(obs_id);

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
drop temporary table if exists temp_mh_latest_created;
create temporary table temp_mh_latest_created (index (encounter_id, concept_id, date_created))
select encounter_id, concept_id, max(date_created) date_created
from temp_obs
where voided = 0
group by encounter_id, concept_id;

drop temporary table if exists temp_mh_latest_obs;
create temporary table temp_mh_latest_obs
select o.encounter_id, o.concept_id, max(o.obs_id) obs_id
from temp_obs o
inner join temp_mh_latest_created c on c.encounter_id = o.encounter_id and c.concept_id = o.concept_id and c.date_created = o.date_created
where o.voided = 0
group by o.encounter_id, o.concept_id;

drop temporary table if exists temp_mh_answers;
create temporary table temp_mh_answers (index (encounter_id, concept_id))
select l.encounter_id, l.concept_id, o.value_numeric, o.value_text, o.value_datetime
from temp_mh_latest_obs l
inner join temp_obs o on o.obs_id = l.obs_id;

update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq1 set t.PHQ9_q1 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq2 set t.PHQ9_q2 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq3 set t.PHQ9_q3 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq4 set t.PHQ9_q4 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq5 set t.PHQ9_q5 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq6 set t.PHQ9_q6 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq7 set t.PHQ9_q7 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq8 set t.PHQ9_q8 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phq9 set t.PHQ9_q9 = a.value_numeric;

update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq1 set t.GAD7_q1 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq2 set t.GAD7_q2 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq3 set t.GAD7_q3 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq4 set t.GAD7_q4 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq5 set t.GAD7_q5 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq6 set t.GAD7_q6 = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gdq7 set t.GAD7_q7 = a.value_numeric;

update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @phqscore set t.PHQ9_score = a.value_numeric;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @gadscore set t.GAD7_score = a.value_numeric;

-- ############## Observations ###################################

set @visit_reason = concept_from_mapping('PIH','6189');
set @analysis_notes = concept_from_mapping('PIH','1364');
set @case_notes = concept_from_mapping('PIH','1336');
set @treatment_plan = concept_from_mapping('PIH','10534');
set @lab_tests = concept_from_mapping('PIH','11762');
set @next_appointment = concept_from_mapping('PIH','5096');

-- visit reasons as obs_value_coded_list_from_temp_using_concept_id() listed them (distinct names, sorted, ' | '),
-- in one grouped pass (P6)
drop temporary table if exists temp_mh_visit_reasons;
create temporary table temp_mh_visit_reasons (index (encounter_id))
select encounter_id, group_concat(distinct concept_name(value_coded, 'en') order by concept_name(value_coded, 'en') separator ' | ') names
from temp_obs
where voided = 0 and concept_id = @visit_reason
group by encounter_id;
update salud_mental_encountero t inner join temp_mh_visit_reasons r on r.encounter_id = t.encounter_id set t.visit_Reason = r.names;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @analysis_notes set t.analysis_notes = a.value_text;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @case_notes set t.case_notes = a.value_text;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @treatment_plan set t.Treatment_plan = a.value_text;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @lab_tests set t.lab_tests_ordered = a.value_text;
update salud_mental_encountero t inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @next_appointment set t.next_appointment = date(a.value_datetime);

-- ############# Medications #####################################

-- First thing is to get all medication obs name obs in order.

select concept_from_mapping('PIH','1282') into @medName;

drop table if exists temp_mh_medication_name_obs;
create temporary table temp_mh_medication_name_obs
(enc_rank int, instructions text, units double)
select encounter_id encounter_id_src,
       obs_id,
       obs_group_id,
       value_drug,
       date_created,
       encounter_id
from   temp_obs 
where  concept_id = @medName; -- AND person_id=51

-- enc_rank = 1 + the number of the encounter's medication name obs before it
-- by obs_group_id (a missing group first), date_created, obs_id
update temp_mh_medication_name_obs t
set t.enc_rank =
    (select count(*) from temp_obs c
     where c.concept_id = @medName
       and c.encounter_id = t.encounter_id
       and (ifnull(c.obs_group_id, -1) < ifnull(t.obs_group_id, -1)
            or (ifnull(c.obs_group_id, -1) = ifnull(t.obs_group_id, -1)
                and (c.date_created < t.date_created
                     or (c.date_created = t.date_created and c.obs_id < t.obs_id))))) + 1;
create index temp_mh_medication_name_obs_idx1 on temp_mh_medication_name_obs(encounter_id, enc_rank);
create index temp_mh_medication_name_obs_idx2 on temp_mh_medication_name_obs(obs_group_id);

-- instructions and units of each medication group: the group's latest entered obs (highest obs_id) of the question.
-- The obs_from_group_id_*_from_temp() helpers used before failed (ERROR 1172) on a group with two such obs.
set @med_instructions = concept_from_mapping('PIH','9072');
set @med_units = concept_from_mapping('PIH','9071');
drop temporary table if exists temp_mh_med_group_latest;
create temporary table temp_mh_med_group_latest
select obs_group_id, concept_id, max(obs_id) obs_id
from temp_obs
where obs_group_id is not null and concept_id in (@med_instructions, @med_units)
group by obs_group_id, concept_id;
create index temp_mh_med_group_latest_gc on temp_mh_med_group_latest(obs_group_id, concept_id);

update temp_mh_medication_name_obs m
inner join temp_mh_med_group_latest l on l.obs_group_id = m.obs_group_id and l.concept_id = @med_instructions
inner join temp_obs o on o.obs_id = l.obs_id
set m.instructions = o.value_text;

update temp_mh_medication_name_obs m
inner join temp_mh_med_group_latest l on l.obs_group_id = m.obs_group_id and l.concept_id = @med_units
inner join temp_obs o on o.obs_id = l.obs_id
set m.units = o.value_numeric;

-- drug names by a join on drug_id: drugName() compares drug_id with a varchar, which can't use the primary key

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_1_obs_group_id = o.obs_group_id, e.medication_1_name = d.name,
    e.medication_1_instructions = o.instructions, e.medication_1_units = o.units
where o.enc_rank = 1;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_2_obs_group_id = o.obs_group_id, e.medication_2_name = d.name,
    e.medication_2_instructions = o.instructions, e.medication_2_units = o.units
where o.enc_rank = 2;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_3_obs_group_id = o.obs_group_id, e.medication_3_name = d.name,
    e.medication_3_instructions = o.instructions, e.medication_3_units = o.units
where o.enc_rank = 3;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_4_obs_group_id = o.obs_group_id, e.medication_4_name = d.name,
    e.medication_4_instructions = o.instructions, e.medication_4_units = o.units
where o.enc_rank = 4;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_5_obs_group_id = o.obs_group_id, e.medication_5_name = d.name,
    e.medication_5_instructions = o.instructions, e.medication_5_units = o.units
where o.enc_rank = 5;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_6_obs_group_id = o.obs_group_id, e.medication_6_name = d.name,
    e.medication_6_instructions = o.instructions, e.medication_6_units = o.units
where o.enc_rank = 6;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_7_obs_group_id = o.obs_group_id, e.medication_7_name = d.name,
    e.medication_7_instructions = o.instructions, e.medication_7_units = o.units
where o.enc_rank = 7;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_8_obs_group_id = o.obs_group_id, e.medication_8_name = d.name,
    e.medication_8_instructions = o.instructions, e.medication_8_units = o.units
where o.enc_rank = 8;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_9_obs_group_id = o.obs_group_id, e.medication_9_name = d.name,
    e.medication_9_instructions = o.instructions, e.medication_9_units = o.units
where o.enc_rank = 9;

update salud_mental_encountero e
    inner join temp_mh_medication_name_obs o on e.encounter_id = o.encounter_id
    left join drug d on d.drug_id = o.value_drug
set e.medication_10_obs_group_id = o.obs_group_id, e.medication_10_name = d.name,
    e.medication_10_instructions = o.instructions, e.medication_10_units = o.units
where o.enc_rank = 10;

-- ---------------------------------------- Prenatal ---------------------------------------------------

select program_id into @anc_program_id from program where uuid='d830a5c1-30a2-4943-93a0-f918772496ec';
-- patients with a (non-voided) ANC enrollment, found once (P6)
drop temporary table if exists temp_anc_patients;
create temporary table temp_anc_patients
select distinct patient_id from patient_program where program_id = @anc_program_id and voided = 0;
create index temp_anc_patients_p on temp_anc_patients(patient_id);

update salud_mental_encountero set prenatal_care = FALSE;
update salud_mental_encountero t
inner join temp_anc_patients a on a.patient_id = t.patient_id
set t.prenatal_care = TRUE;

set @lmp = concept_from_mapping('PIH','968');
update salud_mental_encountero t
inner join temp_mh_answers a on a.encounter_id = t.encounter_id and a.concept_id = @lmp
set t.estimated_delivery_date = date(date_add(a.value_datetime, interval 280 day))
where t.prenatal_care = TRUE;

-- Indicators: from the encounter's diagnoses (PIH 3064) only, as in encuentro_consulta_staging and
-- salud_mental_paciente_staging, not from any obs answered with the concept

set @dx = concept_from_mapping('PIH', '3064');

-- -------------------------------------------- Indicators - psychosis ----------------------------------

select concept_from_mapping('PIH','467') into @Schizophrenia;
select concept_from_mapping('PIH','219') into @psychosis;
select concept_from_mapping('PIH','9518') into @Mania_wo_psychotic;
select concept_from_mapping('PIH','9520') into @Mania_w_psychotic;

update salud_mental_encountero set psychosis = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.psychosis = TRUE
where o.concept_id = @dx and o.value_coded in (@Schizophrenia, @psychosis, @Mania_wo_psychotic, @Mania_w_psychotic);

-- -------------------------------------------- Indicators - mood disorder -------------------------------

select concept_from_mapping('PIH','7947') into @bipolar_disorder;
select concept_from_mapping('PIH','207') into @depression;
select concept_from_mapping('PIH','9527') into @mood_changes;

update salud_mental_encountero set mood_disorder = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.mood_disorder = TRUE
where o.concept_id = @dx and o.value_coded in (@bipolar_disorder, @depression, @mood_changes);

-- -------------------------------------------------------- Indicators - anxiety --------------------------

SELECT concept_id INTO @panick_attack FROM concept WHERE uuid='130967AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @generalised_anxiety FROM concept WHERE uuid='139545AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @anxiety FROM concept WHERE uuid='3ce6b1ee-26fe-102b-80cb-0017a47871b2';
SELECT concept_id INTO @obsessive_compulsive_disorder FROM concept WHERE uuid='132611AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @acute_stress_reaction FROM concept WHERE uuid='149514AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @post_traumatic_stress FROM concept WHERE uuid='a31bbcf1-0374-4160-8cfe-8271e096762d';

update salud_mental_encountero set anxiety = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.anxiety = TRUE
where o.concept_id = @dx and o.value_coded in (@panick_attack, @generalised_anxiety, @anxiety, @obsessive_compulsive_disorder, @acute_stress_reaction, @post_traumatic_stress);

-- ---------------------------------------------------- Indicators - dissociative disorders ------------------

SELECT concept_id INTO @dissociative_disorders FROM concept WHERE uuid='118883AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
update salud_mental_encountero set dissociative_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.dissociative_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@dissociative_disorders);

-- ----------------------------------------------------- Indicators - psychosomatic disorders -----------------

SELECT concept_id INTO @psychosomatic_disorders FROM concept WHERE uuid='489db96c-ef65-40d2-a96b-a2f0c59645fb';
update salud_mental_encountero set psychosomatic_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.psychosomatic_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@psychosomatic_disorders);

-- ---------------------------------------------------- Indicators - eating disorders ---------------------------

SELECT concept_id INTO @eating_disorders FROM concept WHERE uuid='118764AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
update salud_mental_encountero set eating_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.eating_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@eating_disorders);

-- ------------------------------------------------------- Indicators - personality disorders -------------------

SELECT concept_id INTO @personality_disorders FROM concept WHERE uuid='114193AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
update salud_mental_encountero set personality_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.personality_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@personality_disorders);

-- ----------------------------------------- Indicators - conduct disorders ----------------------------------------

SELECT concept_id INTO @conduct_disorder FROM concept WHERE uuid='142513AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @attention_deficit FROM concept WHERE uuid='13cc6ea1-8379-4ec3-ab01-fce1deed31e3';
SELECT concept_from_mapping('PIH','10607') into @autism;
-- oppositional defiant disorder, as in salud_mental_paciente_staging (was the conduct disorder uuid again)
set @oppositional_deficit = concept_from_mapping('PIH','20338');

update salud_mental_encountero set conduct_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.conduct_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@conduct_disorder, @attention_deficit, @autism, @oppositional_deficit);

-- ------------------------------------------------- Indicators - suicidal -------------------------------------

SELECT concept_id INTO @suicidal_thoughts FROM concept WHERE uuid='125562AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @attempted_suicide FROM concept WHERE uuid='148143AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

update salud_mental_encountero set suicidal_ideation = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.suicidal_ideation = TRUE
where o.concept_id = @dx and o.value_coded in (@suicidal_thoughts, @attempted_suicide);

-- ----------------------------------------------  Indicators - grief & Adaptive_disorder ----------------------

SELECT concept_id INTO @grief FROM concept WHERE uuid='121792AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

update salud_mental_encountero set grief = FALSE, adaptive_disorders = FALSE;
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.grief = TRUE
where o.concept_id = @dx and o.value_coded in (@grief);

-- adaptive disorders from their own diagnosis (PIH 14367), as in encuentro_consulta_staging and
-- salud_mental_paciente_staging, not from grief
set @adaptive_disorders = concept_from_mapping('PIH','14367');
update salud_mental_encountero e inner join temp_obs o on e.encounter_id = o.encounter_id set e.adaptive_disorders = TRUE
where o.concept_id = @dx and o.value_coded in (@adaptive_disorders);

-- ------------------------------------ Diagnosis -------------------------------------------------------------------------------------------------------------------------------------------

-- diagnoses as obs_value_coded_list_from_temp_using_concept_id() listed them (distinct names, sorted, ' | '), in
-- Spanish and English, in one grouped pass (P6)
drop temporary table if exists temp_mh_dx_lists;
create temporary table temp_mh_dx_lists (index (encounter_id))
select encounter_id,
	group_concat(distinct concept_name(value_coded, 'es') order by concept_name(value_coded, 'es') separator ' | ') names_es,
	group_concat(distinct concept_name(value_coded, 'en') order by concept_name(value_coded, 'en') separator ' | ') names_en
from temp_obs
where voided = 0 and concept_id = @dx
group by encounter_id;
update salud_mental_encountero t
inner join temp_mh_dx_lists d on d.encounter_id = t.encounter_id
set t.diagnosis = d.names_es,
	t.diagnosis_en = d.names_en;

-- primary diagnosis: as in encuentro_consulta, the diagnosis in the group marked primary (PIH 7537 = PIH 7534),
-- else the latest entered diagnosis of the encounter (highest obs_id)
set @dx = concept_from_mapping('PIH', '3064');
set @dx_order = concept_from_mapping('PIH', '7537');
set @primary_dx = concept_from_mapping('PIH', '7534');

drop temporary table if exists temp_primary_dx_group;
create temporary table temp_primary_dx_group
select obs_group_id from temp_obs
where concept_id = @dx_order and value_coded = @primary_dx and obs_group_id is not null;
create index temp_primary_dx_group_g on temp_primary_dx_group(obs_group_id);

drop temporary table if exists temp_marked_primary_dx;
create temporary table temp_marked_primary_dx
select o.encounter_id, max(o.obs_id) obs_id
from temp_obs o
inner join temp_primary_dx_group g on g.obs_group_id = o.obs_group_id
where o.concept_id = @dx
group by o.encounter_id;
create index temp_marked_primary_dx_e on temp_marked_primary_dx(encounter_id);

drop temporary table if exists temp_latest_dx;
create temporary table temp_latest_dx
select encounter_id, max(obs_id) obs_id
from temp_obs
where concept_id = @dx
group by encounter_id;
create index temp_latest_dx_e on temp_latest_dx(encounter_id);

-- in English: value_coded_name() ignored its locale argument and used the session's @locale
update salud_mental_encountero e
inner join temp_latest_dx l on l.encounter_id = e.encounter_id
left join temp_marked_primary_dx m on m.encounter_id = e.encounter_id
inner join temp_obs o on o.obs_id = coalesce(m.obs_id, l.obs_id)
set e.primary_diagnosis = concept_name(o.value_coded, 'en');

-- --------------------------------------- Final Select -----------------------------------------------------------------------------------------------------------------------------------------
SELECT
    DISTINCT
    CONCAT(@partition,'-',emr_id) as emr_id,
    person_uuid,
    location ,
    age ,
    CONCAT(@partition,'-',encounter_id) as encounter_id,
    encounter_uuid,
    index_asc,
    index_desc,
    encounter_date ,
    date_changed ,
    data_entry_date ,
    data_entry_person ,
    CONCAT(@partition,'-',visit_id) as visit_id,
    mh_visit_date ,
    provider_name ,
    visit_Reason ,
    case_notes ,
    prenatal_care ,
    estimated_delivery_date ,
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
    analysis_notes ,
    visit_end_status ,
    diagnosis,
    primary_diagnosis ,
    psychosis ,
    mood_disorder ,
    anxiety ,
    adaptive_disorders ,
    dissociative_disorders ,
    psychosomatic_disorders ,
    eating_disorders ,
    personality_disorders ,
    conduct_disorders ,
    suicidal_ideation ,
    grief ,
    Treatment_plan ,
    lab_tests_ordered ,
    medication_1_name ,
    medication_1_units ,
    medication_1_instructions ,
    medication_2_name ,
    medication_2_units ,
    medication_2_instructions ,
    medication_3_name ,
    medication_3_units ,
    medication_3_instructions ,
    medication_4_name ,
    medication_4_units ,
    medication_4_instructions ,
    medication_5_name ,
    medication_5_units ,
    medication_5_instructions ,
    medication_6_name ,
    medication_6_units ,
    medication_6_instructions ,
    medication_7_name ,
    medication_7_units ,
    medication_7_instructions ,
    medication_8_name ,
    medication_8_units ,
    medication_8_instructions ,
    medication_9_name ,
    medication_9_units ,
    medication_9_instructions ,
    medication_10_name ,
    medication_10_units ,
    medication_10_instructions ,
    next_appointment
FROM salud_mental_encountero
order by CONCAT(@partition,'-',emr_id), encounter_date;
