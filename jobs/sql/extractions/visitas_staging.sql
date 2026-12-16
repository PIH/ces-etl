set @locale = 'es';
set @partition = '${partitionNum}';
select patient_identifier_type_id into @identifier_type from patient_identifier_type pit where uuid ='506add39-794f-11e8-9bcd-74e5f916c5ec';

drop temporary table if exists temp_visits;
create temporary table temp_visits
(patient_id			int(11),
emr_id				varchar(50),
person_uuid         char(38),
visit_id			int(11),
visit_uuid 	        char(38),
visit_date_started	datetime,
visit_date_stopped	datetime,
visit_date_entered	datetime,
visit_creator		int(11),
visit_user_entered	varchar(255),
visit_type_id		int(11),
visit_type			varchar(255),
checkin_encounter_id	int(11),	
location_id			int(11),
visit_location		varchar(255),
index_asc			int,
index_desc			int);

insert into temp_visits(patient_id, visit_id, visit_date_started, visit_date_stopped, visit_date_entered, visit_type_id, visit_creator, location_id,visit_uuid)
select patient_id, visit_id, date_started, date_stopped, date_created, visit_type_id, creator, location_id, uuid  
from visit v 
where v.voided = 0;

create index temp_visits_vi on temp_visits(visit_id);
create index temp_visits_pi on temp_visits(patient_id);
create index temp_visits_ti on temp_visits(visit_type_id);
create index temp_visits_ci on temp_visits(visit_creator);
create index temp_visits_li on temp_visits(location_id);

update temp_visits t
inner join person p on p.person_id = t.patient_id
set t.person_uuid = p.uuid ;

-- emr_id
DROP TEMPORARY TABLE IF EXISTS temp_identifiers;
CREATE TEMPORARY TABLE temp_identifiers
(
patient_id						INT(11),
emr_id							VARCHAR(25)
);

INSERT INTO temp_identifiers(patient_id)
select distinct patient_id from temp_visits;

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

CREATE INDEX temp_identifiers_p ON temp_identifiers (patient_id);

update temp_visits tv 
inner join temp_identifiers ti on ti.patient_id = tv.patient_id
set tv.emr_id = ti.emr_id;

-- visit type
update temp_visits t
inner join visit_type vt on vt.visit_type_id = t.visit_type_id
set t.visit_type = vt.name;

-- locations
update temp_visits tv 
inner join location l on l.location_id = tv.location_id
set tv.visit_location = l.name;

-- user entered
DROP TEMPORARY TABLE IF EXISTS temp_users;
CREATE TEMPORARY TABLE temp_users
(
creator						INT(11),
creator_name				VARCHAR(255)
);

INSERT INTO temp_users(creator)
select distinct visit_creator from temp_visits;

CREATE INDEX temp_users_c ON temp_users(creator);

-- visit creator as person_name_of_user() gives it (given and family name of the user's non-voided name, preferred
-- first, then the latest created), from an indexed copy of the users' names rather than a lookup per user (P6)
drop temporary table if exists temp_user_names;
create temporary table temp_user_names (index (user_id, preferred, date_created, person_name_id))
select u.user_id, pn.preferred, pn.date_created, pn.person_name_id, concat(pn.given_name, ' ', pn.family_name) person_name
from person_name pn
inner join users u on u.person_id = pn.person_id
inner join (select distinct creator from temp_users) c on c.creator = u.user_id
where pn.voided = 0;
update temp_users t
set t.creator_name = (select n.person_name from temp_user_names n where n.user_id = t.creator
	order by n.preferred desc, n.date_created desc, n.person_name_id desc limit 1);

update temp_visits tv 
inner join temp_users tu on tu.creator = tv.visit_creator
set tv.visit_user_entered = tu.creator_name;


select
CONCAT(@partition,'-',emr_id) "emr_id",
person_uuid,
CONCAT(@partition,'-',visit_id) "visit_id",
visit_uuid,
visit_date_started,
visit_date_stopped,
visit_date_entered,
visit_user_entered,
visit_type,
visit_location,
index_asc,
index_desc
from temp_visits;
