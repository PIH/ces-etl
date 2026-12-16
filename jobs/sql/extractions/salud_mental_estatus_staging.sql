SET @partition = '${partitionNum}';
set @site = '${siteName}';

SELECT program_id INTO @mh_program_id FROM program p WHERE uuid='0e69c3ab-1ccb-430b-b0db-b9760319230f';


SELECT concept_from_mapping('PIH','5240') INTO @lost_followup;
SELECT concept_from_mapping('PIH','1742') INTO @muerte;
SELECT concept_from_mapping('PIH','1744') INTO @transfered;
SELECT concept_from_mapping('PIH','3580') INTO @patient_refused;
SELECT concept_from_mapping('PIH','1574') INTO @patient_refused_2;
SELECT concept_from_mapping('PIH','1714') INTO @completed;


DROP TABLE IF EXISTS salud_mental_estatus;
CREATE TEMPORARY TABLE salud_mental_estatus (
patient_id int,
site varchar(25),
person_uuid char(38),
emr_id varchar(30),
patient_program_uuid char(38),
date_changed date,
emr_instancia varchar(30),
resultado_salud_mental text,
int_rank int,
resultado_salud_mental_fecha datetime,
index_asc int,
index_desc int
);

-- emr_id and location once per patient, not per enrollment row (P6): the location of the first enrollment
-- (initialProgramLocation()), else of the first registration encounter (lowest encounter_id, loc_registered())
drop temporary table if exists temp_mh_patients;
create temporary table temp_mh_patients (patient_id int(11), emr_id varchar(50), emr_instancia varchar(255));
insert into temp_mh_patients (patient_id)
select distinct pp.patient_id
from patient_program pp
inner join person p on pp.patient_id = p.person_id
where pp.program_id = @mh_program_id and pp.voided = 0 and p.voided = 0;
create index temp_mh_patients_p on temp_mh_patients(patient_id);

-- each patient's preferred, then latest created, non-voided EMR id, as patient_identifier() picks it, from an
-- indexed copy of the identifiers rather than a lookup per patient (P6)
select patient_identifier_type_id into @identifier_type from patient_identifier_type pit where uuid = '506add39-794f-11e8-9bcd-74e5f916c5ec';
drop temporary table if exists temp_emr_ids;
create temporary table temp_emr_ids (index (patient_id, preferred, date_created, patient_identifier_id))
select i.patient_id, i.preferred, i.date_created, i.patient_identifier_id, i.identifier
from patient_identifier i
inner join (select distinct patient_id from temp_mh_patients) p on p.patient_id = i.patient_id
where i.identifier_type = @identifier_type and i.voided = 0;
update temp_mh_patients t
set t.emr_id = (select i.identifier from temp_emr_ids i where i.patient_id = t.patient_id
	order by i.preferred desc, i.date_created desc, i.patient_identifier_id desc limit 1);

-- the location of the first enrollment as initialProgramLocation() picks it (earliest enrolled, then earliest
-- completed with open last, then lowest patient_program_id), from an indexed copy of the enrollments (P6)
drop temporary table if exists temp_mh_enrollment_copy;
create temporary table temp_mh_enrollment_copy (index (patient_id, date_enrolled, date_completed, patient_program_id))
select pp.patient_id, pp.date_enrolled, pp.date_completed, pp.patient_program_id, pp.location_id
from patient_program pp
inner join (select distinct patient_id from temp_mh_patients) m on m.patient_id = pp.patient_id
where pp.program_id = @mh_program_id and pp.voided = 0;
update temp_mh_patients t
set t.emr_instancia = (select l.name from temp_mh_enrollment_copy c left join location l on l.location_id = c.location_id
	where c.patient_id = t.patient_id
	order by c.date_enrolled, ifnull(c.date_completed, '9999-12-31'), c.patient_program_id limit 1);

SELECT encounter_type_id INTO @reg_etype_id FROM encounter_type et WHERE et.uuid = '873f968a-73a8-4f9c-ac78-9f4778b751b6';
drop temporary table if exists temp_first_registration;
create temporary table temp_first_registration
select e.patient_id, min(e.encounter_id) encounter_id
from encounter e
inner join temp_mh_patients m on m.patient_id = e.patient_id
where e.encounter_type = @reg_etype_id and e.voided = 0
group by e.patient_id;
create index temp_first_registration_p on temp_first_registration(patient_id);

update temp_mh_patients m
inner join temp_first_registration r on r.patient_id = m.patient_id
inner join encounter e on e.encounter_id = r.encounter_id
left join location l on l.location_id = e.location_id
set m.emr_instancia = l.name
where m.emr_instancia is null;

insert into salud_mental_estatus (site,patient_id, emr_id, person_uuid, emr_instancia, resultado_salud_mental, 
								  int_rank,resultado_salud_mental_fecha, patient_program_uuid, date_changed)
SELECT DISTINCT @site, pp.patient_id, null 'emr_id', p.uuid,
               null 'emr_instancia', 'Inscrito' as 'resultado_salud_mental' ,
               1 as int_rank, pp.date_enrolled  'resultado_salud_mental_fecha', 
               pp.uuid AS patient_program_uuid, pp.date_changed
FROM patient_program pp 
INNER JOIN person p ON pp.patient_id =p.person_id 
WHERE program_id =@mh_program_id and pp.voided = 0 and p.voided=0
union all
SELECT DISTINCT @site, pp.patient_id, null 'emr_id',  p.uuid,
              null 'emr_instancia',
			  concept_name(pp.outcome_concept_id,'es') as 'resultado_salud_mental' ,
			  case when pp.outcome_concept_id =@lost_followup then 2
			  when pp.outcome_concept_id =@transfered then 3
			  when (pp.outcome_concept_id =@patient_refused or pp.outcome_concept_id =@patient_refused_2) then 4
			  when pp.outcome_concept_id =@completed then 5
			  when pp.outcome_concept_id =@muerte then 6 end as int_rank,
			  date_completed  'resultado_salud_mental_fecha',
			  pp.uuid AS patient_program_uuid, pp.date_changed
FROM patient_program pp 
INNER JOIN person p ON pp.patient_id =p.person_id and pp.voided = 0 and p.voided=0
WHERE program_id =@mh_program_id and outcome_concept_id is not null 
;
create index salud_mental_estatus_p on salud_mental_estatus(patient_id);

update salud_mental_estatus t
inner join temp_mh_patients m on m.patient_id = t.patient_id
set t.emr_id = m.emr_id,
	t.emr_instancia = m.emr_instancia;

-- -----------------------------------------

select 
distinct 
patient_id,
CONCAT(@partition,'-',emr_id) "emr_id" ,
person_uuid,
patient_program_uuid,
date_changed,
emr_instancia,
resultado_salud_mental,
resultado_salud_mental_fecha,
int_rank,
index_asc,
index_desc
from salud_mental_estatus
order by patient_id desc,resultado_salud_mental_fecha desc, index_desc asc;
