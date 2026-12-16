
SET @partition = '${partitionNum}';
set @site = '${siteName}';
select program_id into @hypertension from program p where uuid='6959057e-9a5c-40ba-a878-292ba4fc35bc';
select patient_identifier_type_id into @identifier_type from patient_identifier_type pit where uuid ='506add39-794f-11e8-9bcd-74e5f916c5ec';
select program_id into @hrts_program_id from program p where uuid = '6cceab45-756f-427b-b2da-0e469d4a87e0';

drop temporary table if exists programas;
create temporary table programas(
patient_id int, 
site varchar(25),
person_uuid char(38),
patient_program_uuid char(38),
emr_id varchar(50),
emr_instance varchar(50),
program varchar(50),
program_id int,
date_created datetime,
hearts bit,
hearts_date date,
date_enrolled datetime,
date_completed datetime,
status varchar(50),
last_updated datetime,
index_asc int,
index_desc int
);

-- All Programs 
insert into programas(site,patient_id,patient_program_uuid, emr_instance,program,program_id,date_created,date_enrolled,date_completed,last_updated, status)
select  @site, pp.patient_id,
		pp.uuid,
		l.name emr_instance,
		p.name program,
		pp.program_id,
		pp.date_created,
		pp.date_enrolled,
		pp.date_completed,
		if(pp.date_changed > pp.date_created, pp.date_changed, pp.date_created),
		cn.name status
		from patient_program pp
left outer join program p on pp.program_id =p.program_id 
left outer join location l on l.location_id = pp.location_id
left outer join concept_name cn on pp.outcome_concept_id = cn.concept_id and cn.voided=0 and cn.locale='en' and cn.locale_preferred=1
where pp.voided=0;

create index programas_p on programas(patient_id);

update programas t 
inner join person p on p.person_id = t.patient_id
set t.person_uuid = p.uuid;

-- emr_id, once per patient: preferred, then latest created (patient_identifier())
drop temporary table if exists temp_identifiers;
create temporary table temp_identifiers (patient_id int(11), emr_id varchar(50));
insert into temp_identifiers (patient_id)
select distinct patient_id from programas;
create index temp_identifiers_p on temp_identifiers(patient_id);
-- each patient's preferred, then latest created, non-voided EMR id, as patient_identifier() picks it, from an
-- indexed copy of the identifiers rather than a lookup per patient (P6)
drop temporary table if exists temp_emr_ids;
create temporary table temp_emr_ids (index (patient_id, preferred, date_created, patient_identifier_id))
select i.patient_id, i.preferred, i.date_created, i.patient_identifier_id, i.identifier
from patient_identifier i
inner join (select distinct patient_id from temp_identifiers) p on p.patient_id = i.patient_id
where i.identifier_type = @identifier_type and i.voided = 0;
update temp_identifiers t
set t.emr_id = (select i.identifier from temp_emr_ids i where i.patient_id = t.patient_id
	order by i.preferred desc, i.date_created desc, i.patient_identifier_id desc limit 1);

update programas t 
inner join temp_identifiers ti on ti.patient_id = t.patient_id
set t.emr_id = ti.emr_id;


set @hearts_1 = concept_from_mapping('PIH','13705');
set @hearts_2 = concept_from_mapping('PIH','13703');

drop temporary table if exists temp_hearts_obs;
create temporary table temp_hearts_obs
select person_id, cast(obs_datetime as date) obs_date
from obs
where concept_id in (@hearts_1, @hearts_2)
and voided = 0;
create index temp_hearts_obs_pd on temp_hearts_obs(person_id, obs_date);

update programas p
set hearts_date = (
select  min(o.obs_date)
from temp_hearts_obs o 
where o.person_id=p.patient_id
and o.obs_date between cast(p.date_enrolled as date)  and COALESCE(p.date_completed, CURRENT_DATE()))
where p.program_id=@hypertension;

update programas p
set hearts = if(hearts_date is null, false, true)
where p.program_id=@hypertension;
    
select 
CONCAT(@partition,'-',emr_id) "emr_id",
person_uuid,
patient_program_uuid,
emr_instance,
program,
hearts,
hearts_date,
cast(date_enrolled as date) date_enrolled,
cast(date_completed as date)  as date_unenroll,
status,
last_updated,
index_asc,
index_desc,
program_id,
date_created
from programas
where emr_id is not null
and program_id <> @hrts_program_id
order by emr_id, index_asc;
