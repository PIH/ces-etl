SET sql_safe_updates = 0;
SET @partition = '${partitionNum}';
SET @vitals_encounter = (SELECT encounter_type_id FROM encounter_type WHERE uuid = '4fb47712-34a6-40d2-8ed3-e153abbd25b7');

DROP TEMPORARY TABLE IF EXISTS temp_vitals;
CREATE TEMPORARY TABLE temp_vitals
(
    all_vitals_id		int(11) PRIMARY KEY AUTO_INCREMENT,
	patient_id			int(11),
	person_uuid			char(38),
	emr_id          	VARCHAR(25),
	visit_id			int(11),
    encounter_id		int(11),
    encounter_uuid			char(38),
    encounter_location_id	int(11),
    encounter_location	varchar(255),
    encounter_datetime	datetime,
    encounter_provider_id	int(11),
    provider_id int,
    encounter_provider 	VARCHAR(255),
    date_entered		datetime,
    creator				int(11),
    user_entered		varchar(255),
    height				double,
    weight				double,
    bmi 				double,
    systolic_bp			int,
    diastolic_bp		int,
    o2_saturation		double,
    fasting 			boolean,
    glucose 			double,
    temperature			double,
    heart_rate			double,
    respiratory_rate	double,
    phq2				int,
    gad2				int,
    chief_complaint		text,
    index_asc			int,
    index_desc			int
    );
   
insert into temp_vitals(patient_id, visit_id, encounter_id, encounter_uuid, encounter_datetime, date_entered, creator, encounter_location_id)   
select e.patient_id,  visit_id, e.encounter_id, e.uuid , e.encounter_datetime, e.date_created, e.creator, e.location_id  from encounter e
where e.encounter_type = @vitals_encounter
and e.voided = 0
order by e.encounter_id;

create index temp_vitals_ei on temp_vitals(encounter_id);
create index temp_vitals_pi on temp_vitals(patient_id);
create index temp_vitals_li on temp_vitals(encounter_location_id);
create index temp_vitals_ci on temp_vitals(creator);

-- emr_id
DROP TEMPORARY TABLE IF EXISTS temp_identifiers;
CREATE TEMPORARY TABLE temp_identifiers
(
patient_id						INT(11),
emr_id							VARCHAR(25)
);

INSERT INTO temp_identifiers(patient_id)
select distinct patient_id from temp_vitals;

CREATE INDEX temp_identifiers_p ON temp_identifiers (patient_id);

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

update temp_vitals tv 
inner join temp_identifiers ti on ti.patient_id = tv.patient_id
set tv.emr_id = ti.emr_id;

-- provider name: the encounter's first provider (lowest encounter_provider_id)
DROP TEMPORARY TABLE IF EXISTS temp_first_provider;
CREATE TEMPORARY TABLE temp_first_provider
select ep.encounter_id, min(ep.encounter_provider_id) encounter_provider_id
from encounter_provider ep
inner join temp_vitals tv on ep.encounter_id = tv.encounter_id
where ep.voided = 0
group by ep.encounter_id;
CREATE INDEX temp_first_provider_e ON temp_first_provider (encounter_id);

update temp_vitals tv 
inner join temp_first_provider fp on fp.encounter_id = tv.encounter_id
inner join encounter_provider ep on ep.encounter_provider_id = fp.encounter_provider_id
set tv.encounter_provider_id = ep.encounter_provider_id,
tv.provider_id=ep.provider_id ;
create index temp_vitals_pri on temp_vitals(provider_id);

DROP TEMPORARY TABLE IF EXISTS temp_providers;
CREATE TEMPORARY TABLE temp_providers
(
provider_id						INT(11),
provider_name					VARCHAR(255)
);

INSERT INTO temp_providers(provider_id)
select distinct provider_id from temp_vitals
where provider_id is not null;

-- provider name as provider_name_from_provider_id() gives it (given and family name of the provider's non-voided
-- name, preferred first, then the latest created), from an indexed copy of the providers' names rather than a
-- lookup per provider (P6)
drop temporary table if exists temp_provider_names;
create temporary table temp_provider_names (index (provider_id, preferred, date_created, person_name_id))
select p.provider_id, pn.preferred, pn.date_created, pn.person_name_id, concat(pn.given_name, ' ', pn.family_name) person_name
from person_name pn
inner join provider p on p.person_id = pn.person_id
inner join (select distinct provider_id from temp_providers) c on c.provider_id = p.provider_id
where pn.voided = 0;
update temp_providers t
set t.provider_name = (select n.person_name from temp_provider_names n where n.provider_id = t.provider_id
	order by n.preferred desc, n.date_created desc, n.person_name_id desc limit 1);

CREATE INDEX temp_providers_p ON temp_providers (provider_id);

update temp_vitals tv 
inner join temp_providers tp on tp.provider_id = tv.provider_id
set tv.encounter_provider = tp.provider_name;

-- location name
DROP TEMPORARY TABLE IF EXISTS temp_locations;
CREATE TEMPORARY TABLE temp_locations
(
location_id						INT(11),
location_name					VARCHAR(255)
);

INSERT INTO temp_locations(location_id)
select distinct encounter_location_id from temp_vitals tv;

update temp_locations t set location_name  = location_name(location_id);	

CREATE INDEX temp_locations_l ON temp_locations (location_id);

update temp_vitals tv 
inner join temp_locations tl on tl.location_id = tv.encounter_location_id
set tv.encounter_location = tl.location_name;

-- user entered
DROP TEMPORARY TABLE IF EXISTS temp_creators;
CREATE TEMPORARY TABLE temp_creators
(
creator						INT(11),
user_entered				VARCHAR(255)
);

INSERT INTO temp_creators(creator)
select distinct creator from temp_vitals tv;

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

CREATE INDEX temp_creators_c ON temp_creators (creator);

update temp_vitals tv 
inner join temp_creators tc on tc.creator = tv.creator
set tv.user_entered = tc.user_entered;
-- ---------------------------
set @weight =  CONCEPT_FROM_MAPPING('PIH', '5089');
set @height =  CONCEPT_FROM_MAPPING('PIH', '5090');
set @temp =  CONCEPT_FROM_MAPPING('PIH', '5088');
set @sbp = concept_from_mapping('PIH','5085');
set @dbp = concept_from_mapping('PIH','5086');
set @o2 =  CONCEPT_FROM_MAPPING('PIH', '5092');
set @fast = concept_from_mapping('PIH','6689');
set @yes = concept_from_mapping('PIH','1065');
set @no = concept_from_mapping('PIH','1066');
set @glcs = concept_from_mapping('PIH','887');
set @hr =  CONCEPT_FROM_MAPPING('PIH', '5087');
set @rr =  CONCEPT_FROM_MAPPING('PIH', '5242');
set @phq2 = concept_from_mapping('PIH','13652');
set @gad2 = concept_from_mapping('PIH','13653');
set @cc =  CONCEPT_FROM_MAPPING('PIH', '10137');


DROP TEMPORARY TABLE IF EXISTS temp_obs;
create temporary table temp_obs 
select o.obs_id, o.voided ,o.obs_group_id , o.encounter_id, o.person_id, o.concept_id, o.value_coded, o.value_numeric, o.value_text,o.value_datetime, o.comments 
from obs o
inner join temp_vitals t on t.encounter_id = o.encounter_id
where o.voided = 0
and o.concept_id in (
@height,
@weight,
@temp,
@sbp,
@dbp,
@o2,
@fast,
@glcs,
@hr,
@rr,
@phq2,
@gad2,
@cc);

create index temp_obs_concept_id on temp_obs(encounter_id,concept_id);
create index temp_obs_oi on temp_obs(obs_id);

-- each column below: the encounter's latest entered obs (highest obs_id) of its concept (P10)
drop temporary table if exists temp_obs_latest;
create temporary table temp_obs_latest
select encounter_id, concept_id, max(obs_id) obs_id
from temp_obs
group by encounter_id, concept_id;
create index temp_obs_latest_ec on temp_obs_latest(encounter_id, concept_id);
   
-- weight   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @weight
inner join temp_obs o ON o.obs_id = l.obs_id
SET weight = o.value_numeric;

-- height   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @height
inner join temp_obs o ON o.obs_id = l.obs_id
SET height = o.value_numeric;

-- BMI, from the row's own height and weight (no copy of the table to join back to, P9)
UPDATE temp_vitals cp 
SET cp.bmi = round(CASE WHEN (cp.height IS NOT NULL and  cp.weight is not null) THEN  
						 (cp.weight/NULLIF((cp.height/100) * (cp.height/100), 0))END, 1);

-- temp   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @temp
inner join temp_obs o ON o.obs_id = l.obs_id
SET temperature = o.value_numeric;

-- blood preasure   

UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @sbp
inner join temp_obs o ON o.obs_id = l.obs_id
SET systolic_bp = o.value_numeric;

UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @dbp
inner join temp_obs o ON o.obs_id = l.obs_id
SET diastolic_bp = o.value_numeric;

-- o2_saturation   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @o2
inner join temp_obs o ON o.obs_id = l.obs_id
SET o2_saturation = o.value_numeric;

-- fast: yes 1, no 0, as in encuentro_consulta_staging
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @fast
inner join temp_obs o ON o.obs_id = l.obs_id
SET fasting = if(o.value_coded = @yes, 1, if(o.value_coded = @no, 0, null));

-- glcouse   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @glcs
inner join temp_obs o ON o.obs_id = l.obs_id
SET glucose = o.value_numeric;

-- hr   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @hr
inner join temp_obs o ON o.obs_id = l.obs_id
SET heart_rate = o.value_numeric;

-- respiratory_rate   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @rr
inner join temp_obs o ON o.obs_id = l.obs_id
SET respiratory_rate = o.value_numeric;

-- PHQ2   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @phq2
inner join temp_obs o ON o.obs_id = l.obs_id
SET phq2 = o.value_numeric;

-- GAD2   
UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @gad2
inner join temp_obs o ON o.obs_id = l.obs_id
SET gad2 = o.value_numeric;

-- chief_complaint   

UPDATE temp_vitals t
inner join temp_obs_latest l ON t.encounter_id = l.encounter_id
        AND l.concept_id = @cc
inner join temp_obs o ON o.obs_id = l.obs_id
SET chief_complaint = o.value_text;

-- person UUID
update temp_vitals t 
inner join person p on p.person_id = t.patient_id
set t.person_uuid = p.uuid;

select 
    CONCAT(@partition,'-',all_vitals_id) "all_vitals_id",
	CONCAT(@partition,'-',emr_id) "emr_id",
	person_uuid,
	CONCAT(@partition,'-',visit_id) "visit_id",
	CONCAT(@partition,'-',encounter_id) "encounter_id",
	encounter_uuid,
	encounter_location,
	encounter_datetime,
	encounter_provider,
	cast(date_entered as date) date_entered,
	user_entered,
    height,
    weight,
    bmi,
    systolic_bp,
    diastolic_bp,
    o2_saturation,
    fasting,
    glucose,
    temperature,
    heart_rate,
    respiratory_rate,
    phq2,
    gad2,
    chief_complaint,
    index_asc,
    index_desc
from temp_vitals; 
