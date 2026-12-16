SET @locale = GLOBAL_PROPERTY_VALUE('default_locale', 'en');
SET @partition = '${partitionNum}';

set @visit_dx = concept_from_mapping('PIH','Visit Diagnoses');
set @coded_dx = concept_from_mapping('PIH','DIAGNOSIS');
set @noncoded_dx = concept_from_mapping('PIH','Diagnosis or problem, non-coded');
set @dx_order = concept_from_mapping('PIH','7537');
set @primary_dx = concept_from_mapping('PIH','7534');
set @dx_certainty = concept_from_mapping('PIH','1379');
set @first_time = concept_from_mapping('PIH','1345');

DROP TEMPORARY TABLE IF EXISTS temp_diagnoses;
CREATE TEMPORARY TABLE temp_diagnoses
(
    patient_id				int(11),
	emr_id 					varchar(50),
	visit_id				int(11),
 	encounter_id			int(11),
 	obs_uuid 		 		char(38),
 	person_uuid				char(38),
	obs_id					int(11),
	encounter_location	 	varchar(255),
	encounter_datetime		datetime,
	encounter_type 			varchar(255),
	date_created			datetime,
	user_entered			varchar(255),
	coded_dx_concept_id		int(11),
	coded_diagnosis			varchar(255),
	icd_10_code				varchar(255),
	non_coded_diagnosis		varchar(255),
	primary_diagnosis		bit,
	first_time				bit
);	

insert into temp_diagnoses (
	patient_id,
	encounter_id,
	obs_id,
	obs_uuid,
	date_created
)
select 
	o.person_id,
	o.encounter_id,
	o.obs_id,
	o.uuid,
	o.date_created 
from obs o 
where concept_id = @visit_dx
AND o.voided = 0
;

create index temp_diagnoses_e on temp_diagnoses(encounter_id);
create index temp_diagnoses_p on temp_diagnoses(patient_id);
create index temp_diagnoses_o on temp_diagnoses(obs_id);

-- emr_id, once per patient
DROP TEMPORARY TABLE IF EXISTS temp_identifiers;
CREATE TEMPORARY TABLE temp_identifiers (patient_id int(11), emr_id varchar(50));
insert into temp_identifiers (patient_id)
select distinct patient_id from temp_diagnoses;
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

update temp_diagnoses t
inner join temp_identifiers ti on ti.patient_id = t.patient_id
set t.emr_id = ti.emr_id;

-- encounter level information
DROP TEMPORARY TABLE IF EXISTS temp_dx_encounter;
CREATE TEMPORARY TABLE temp_dx_encounter
(
   	patient_id					int(11),
   	visit_id					int(11),
	encounter_id				int(11),
	obs_uuid					char(38),
	encounter_location			varchar(255),
	encounter_datetime			datetime,
	creator						int(11),
	user_entered				varchar(255),
	encounter_type 				varchar(255)
    );
   
insert into temp_dx_encounter(patient_id,encounter_id)
select distinct patient_id, encounter_id from temp_diagnoses;

create index temp_dx_encounter_e on temp_dx_encounter(encounter_id);

-- type and location names by a join, user entered once per user (P6)
update temp_dx_encounter t
inner join encounter e on e.encounter_id = t.encounter_id
left join encounter_type et on et.encounter_type_id = e.encounter_type
left join location l on l.location_id = e.location_id
set t.creator = e.creator,
	t.encounter_type = et.name,
	t.encounter_datetime = e.encounter_datetime,
	t.encounter_location = l.name,
	t.visit_id = e.visit_id 
	;
create index temp_dx_encounter_c on temp_dx_encounter(creator);

drop temporary table if exists temp_creators;
create temporary table temp_creators (creator int(11), user_entered varchar(255));
insert into temp_creators (creator)
select distinct creator from temp_dx_encounter;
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

update temp_dx_encounter t
inner join temp_creators tc on tc.creator = t.creator
set t.user_entered = tc.user_entered;
	
update temp_diagnoses td
inner join temp_dx_encounter tde on tde.encounter_id = td.encounter_id
set td.encounter_datetime = tde.encounter_datetime,
	td.encounter_type = tde.encounter_type,
	td.user_entered = tde.user_entered,
	td.encounter_location = tde.encounter_location,
	td.visit_id = tde.visit_id
	;

 -- diagnosis info
DROP TEMPORARY TABLE IF EXISTS temp_obs;
create temporary table temp_obs 
select o.obs_id, o.obs_datetime ,o.obs_group_id , o.encounter_id, o.person_id, o.concept_id, o.value_coded, o.value_text, o.value_coded_name_id 
from obs o
inner join temp_diagnoses t on t.obs_id = o.obs_group_id
where o.voided = 0;

create index temp_obs_concept_id on temp_obs(concept_id);
create index temp_obs_ci1 on temp_obs(obs_group_id, concept_id);
create index temp_obs_oi on temp_obs(obs_id);

-- coded and non-coded diagnosis: the latest entered obs (highest obs_id) of the group (P10)
drop temporary table if exists temp_obs_latest;
create temporary table temp_obs_latest
select obs_group_id, concept_id, max(obs_id) obs_id
from temp_obs
group by obs_group_id, concept_id;
create index temp_obs_latest_gc on temp_obs_latest(obs_group_id, concept_id);
       
 update temp_diagnoses t
 inner join temp_obs_latest l on l.obs_group_id = t.obs_id and l.concept_id = @coded_dx
 inner join temp_obs o on o.obs_id = l.obs_id
 set coded_diagnosis = concept_name(o.value_coded,@locale),
	coded_dx_concept_id = o.value_coded;

 update temp_diagnoses t
 inner join temp_obs_latest l on l.obs_group_id = t.obs_id and l.concept_id = @noncoded_dx
 inner join temp_obs o on o.obs_id = l.obs_id
 set non_coded_diagnosis = o.value_text,
	coded_diagnosis = 'Diagnóstico sin codificación';

update temp_diagnoses t
inner join temp_obs o on o.obs_group_id = t.obs_id and o.concept_id = @dx_order and o.value_coded = @primary_dx
set t.primary_diagnosis = 1;

update temp_diagnoses t
inner join temp_obs o on o.obs_group_id = t.obs_id and o.concept_id = @dx_certainty and o.value_coded = @first_time
set t.first_time = 1;

-- ICD-10 code as retrieveICD10() gives it, in one grouped pass over the diagnosis concepts' mappings rather than a
-- lookup per concept (P6): of the non-retired ICD-10-WHO terms, the lowest code mapped SAME-AS, else the lowest code
drop temporary table if exists temp_icd10;
create temporary table temp_icd10 (concept_id int(11), icd_10_code varchar(255));
insert into temp_icd10 (concept_id)
select distinct coded_dx_concept_id from temp_diagnoses where coded_dx_concept_id is not null;
create index temp_icd10_c on temp_icd10(concept_id);

drop temporary table if exists temp_icd10_codes;
create temporary table temp_icd10_codes (index (concept_id))
select crm.concept_id,
	min(if(cmt.uuid = '35543629-7d8c-11e1-909d-c80aa9edcf4e', crt.code, null)) same_as_code,
	min(crt.code) any_code
from temp_icd10 i
inner join concept_reference_map crm on crm.concept_id = i.concept_id
inner join concept_reference_term crt on crt.concept_reference_term_id = crm.concept_reference_term_id and crt.retired = 0
inner join concept_reference_source crs on crs.concept_source_id = crt.concept_source_id and crs.retired = 0 and crs.name = 'ICD-10-WHO'
inner join concept_map_type cmt on cmt.concept_map_type_id = crm.concept_map_type_id
group by crm.concept_id;

update temp_icd10 t
inner join temp_icd10_codes c on c.concept_id = t.concept_id
set t.icd_10_code = ifnull(c.same_as_code, c.any_code);

update temp_diagnoses t
inner join temp_icd10 i on i.concept_id = t.coded_dx_concept_id
set t.icd_10_code = i.icd_10_code;

update temp_diagnoses t 
inner join person p on p.person_id = t.patient_id
set t.person_uuid = p.uuid;

select 
CONCAT(@partition,'-',emr_id) "emr_id",
person_uuid,
CONCAT(@partition,'-',visit_id) "visit_id",
CONCAT(@partition,'-',encounter_id) "encounter_id",
obs_uuid,
CONCAT(@partition,'-',obs_id) "obs_id",
encounter_location,
encounter_datetime,
encounter_type,
date_created,
user_entered,
coded_diagnosis,
icd_10_code,
non_coded_diagnosis,
primary_diagnosis,
first_time
from temp_diagnoses;
