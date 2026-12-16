SET @locale = GLOBAL_PROPERTY_VALUE('default_locale', 'en');
SET @partition = '${partitionNum}';

DROP TEMPORARY TABLE IF EXISTS temp_medications;
CREATE TEMPORARY TABLE temp_medications
(
 medications_id       int PRIMARY KEY AUTO_INCREMENT,
 patient_id           int(11), 
 person_uuid          char(38),
 emr_id               varchar(50),  
 obs_group_id         int(11),       
 encounter_id         int(11),    
 encounter_uuid       char(38),
 encounter_date       datetime,
 encounter_location   varchar(255),
 medication           varchar(255), 
 boxes_jars           double,
 duration             double,       
 duration_units       varchar(255), 
 admin_inxs           text,         
 dose1_dose           double,       
 dose1_dose_units     varchar(255), 
 dose1_morning        boolean,      
 dose1_morning_text   varchar(255), 
 dose1_noon           boolean,      
 dose1_noon_text      varchar(255), 
 dose1_afternoon      boolean,      
 dose1_afternoon_text varchar(255),  
 dose1_evening        boolean,      
 dose1_evening_text   varchar(255), 
 dose2_dose           double,       
 dose2_dose_units     varchar(255), 
 dose2_morning        boolean,      
 dose2_morning_text   varchar(255), 
 dose2_noon           boolean,      
 dose2_noon_text      varchar(255), 
 dose2_afternoon      boolean,      
 dose2_afternoon_text varchar(255),  
 dose2_evening        boolean,      
 dose2_evening_text   varchar(255),
 index_asc            int,
 index_desc           int
);	

set @prescription_construct = concept_from_mapping('PIH','14822');

insert into temp_medications
	(patient_id,
	encounter_id,
	obs_group_id)
select 
	o.person_id,
	o.encounter_id ,
	o.obs_id
from obs o 
where concept_id = @prescription_construct
and o.voided = 0
order by o.obs_id
;

create index temp_medications_ogi on temp_medications(obs_group_id);
create index temp_medications_pi on temp_medications(patient_id);
create index temp_medications_ei on temp_medications(encounter_id);

update temp_medications t
inner join encounter e on t.encounter_id = e.encounter_id 
left join location l on l.location_id = e.location_id
set encounter_location = l.name,
	encounter_uuid = e.uuid,
	encounter_date = e.encounter_datetime ;

update temp_medications t
inner join person p on t.patient_id = p.person_id 
set person_uuid = p.uuid;

-- emr_id, once per patient
drop temporary table if exists temp_identifiers;
create temporary table temp_identifiers (patient_id int(11), emr_id varchar(50));
insert into temp_identifiers (patient_id)
select distinct patient_id from temp_medications;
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

update temp_medications t
inner join temp_identifiers ti on ti.patient_id = t.patient_id
set t.emr_id = ti.emr_id;

set @medication = concept_from_mapping('PIH','1282');
set @boxes_jars = concept_from_mapping('PIH','15173');
set @duration = concept_from_mapping('PIH','9075');
set @duration_units = concept_from_mapping('PIH','6412');
set @admin_inxs = concept_from_mapping('PIH','9072');
set @dose1_dose = concept_from_mapping('PIH','9073');
set @dose1_dose_units = concept_from_mapping('PIH','10744');
set @dose2_dose = concept_from_mapping('PIH','14824');
set @dose2_dose_units = concept_from_mapping('PIH','14825');
set @part_of_day = concept_from_mapping('PIH','7392');
set @part_of_day2 = concept_from_mapping('PIH','14823');
set @morning = concept_from_mapping('PIH','6105');
set @noon = concept_from_mapping('PIH','3425');
set @afternoon = concept_from_mapping('PIH','7393');
set @evening = concept_from_mapping('PIH','6106');

-- the prescriptions' member obs, read once (P6)
drop temporary table if exists temp_medication_obs;
create temporary table temp_medication_obs
select o.obs_id, o.obs_group_id, o.concept_id, o.obs_datetime, o.date_created,
	o.value_numeric, o.value_coded, o.value_drug, o.value_text, o.comments
from obs o
inner join temp_medications t on t.obs_group_id = o.obs_group_id
where o.voided = 0
and o.concept_id in (@medication, @boxes_jars, @duration, @duration_units, @admin_inxs, @dose1_dose, @dose1_dose_units,
	@dose2_dose, @dose2_dose_units, @part_of_day, @part_of_day2);
create index temp_medication_obs_gc on temp_medication_obs(obs_group_id, concept_id);

-- as obs_from_group_id_value_drug(): distinct drug names in name order
update temp_medications t
set medication = (
	select group_concat(distinct d.name order by d.name separator ' | ')
	from temp_medication_obs o
	inner join drug d on d.drug_id = o.value_drug
	where o.obs_group_id = t.obs_group_id and o.concept_id = @medication);

-- numeric values as obs_from_group_id_value_numeric(): latest obs_datetime, then obs_id
update temp_medications t
set boxes_jars = (select o.value_numeric from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @boxes_jars
	order by o.obs_datetime desc, o.obs_id desc limit 1);

update temp_medications t
set duration = (select o.value_numeric from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @duration
	order by o.obs_datetime desc, o.obs_id desc limit 1);

update temp_medications t
set dose1_dose = (select o.value_numeric from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @dose1_dose
	order by o.obs_datetime desc, o.obs_id desc limit 1);

update temp_medications t
set dose2_dose = (select o.value_numeric from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @dose2_dose
	order by o.obs_datetime desc, o.obs_id desc limit 1);

-- coded values as obs_from_group_id_value_coded(): latest date_created, then obs_id
update temp_medications t
set duration_units = concept_name((select o.value_coded from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @duration_units
	order by o.date_created desc, o.obs_id desc limit 1), @locale);

update temp_medications t
set dose1_dose_units = concept_name((select o.value_coded from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @dose1_dose_units
	order by o.date_created desc, o.obs_id desc limit 1), @locale);

update temp_medications t
set dose2_dose_units = concept_name((select o.value_coded from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @dose2_dose_units
	order by o.date_created desc, o.obs_id desc limit 1), @locale);

update temp_medications t
set admin_inxs = (select o.value_text from temp_medication_obs o
	where o.obs_group_id = t.obs_group_id and o.concept_id = @admin_inxs
	order by o.date_created desc, o.obs_id desc limit 1);

-- one part-of-day obs per prescription, question and answer: the latest entered (P10)
drop temporary table if exists temp_part_of_day;
create temporary table temp_part_of_day
select obs_group_id, concept_id, value_coded, max(obs_id) obs_id
from temp_medication_obs
where concept_id in (@part_of_day, @part_of_day2)
group by obs_group_id, concept_id, value_coded;
create index temp_part_of_day_i on temp_part_of_day(obs_group_id, concept_id, value_coded);

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day
	and p.value_coded = @morning
inner join obs o on o.obs_id = p.obs_id
set dose1_morning = if(o.obs_id is null,null,1),
	dose1_morning_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day
	and p.value_coded = @noon
inner join obs o on o.obs_id = p.obs_id
set dose1_noon = if(o.obs_id is null,null,1),
	dose1_noon_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day
	and p.value_coded = @afternoon
inner join obs o on o.obs_id = p.obs_id
set dose1_afternoon = if(o.obs_id is null,null,1),
	dose1_afternoon_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day
	and p.value_coded = @evening
inner join obs o on o.obs_id = p.obs_id
set dose1_evening = if(o.obs_id is null,null,1),
	dose1_evening_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day2
	and p.value_coded = @morning
inner join obs o on o.obs_id = p.obs_id
set dose2_morning = if(o.obs_id is null,null,1),
	dose2_morning_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day2
	and p.value_coded = @noon
inner join obs o on o.obs_id = p.obs_id
set dose2_noon = if(o.obs_id is null,null,1),
	dose2_noon_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day2
	and p.value_coded = @afternoon
inner join obs o on o.obs_id = p.obs_id
set dose2_afternoon = if(o.obs_id is null,null,1),
	dose2_afternoon_text = o.comments;

update temp_medications t
inner join temp_part_of_day p on p.obs_group_id = t.obs_group_id
	and p.concept_id = @part_of_day2
	and p.value_coded = @evening
inner join obs o on o.obs_id = p.obs_id
set dose2_evening = if(o.obs_id is null,null,1),
	dose2_evening_text = o.comments;

select
    CONCAT(@partition,'-',medications_id) "medication_id",
	person_uuid,
	emr_id,
	CONCAT(@partition,'-',encounter_id) "encounter_id",
	encounter_uuid,
	encounter_date,
	encounter_location,
	medication,
	boxes_jars,
	duration,
	duration_units,
	admin_inxs,
	dose1_dose,
	dose1_dose_units,
	dose1_morning,
	dose1_morning_text,
	dose1_noon,
	dose1_noon_text,
	dose1_afternoon,
	dose1_afternoon_text,
	dose1_evening,
	dose1_evening_text,
	dose2_dose,
	dose2_dose_units,
	dose2_morning,
	dose2_morning_text,
	dose2_noon,
	dose2_noon_text,
	dose2_afternoon,
	dose2_afternoon_text,
	dose2_evening,
	dose2_evening_text,
	index_asc,
	index_desc
from temp_medications;
