SET @partition = '${partitionNum}';

select patient_identifier_type_id into @identifier_type from patient_identifier_type pit where uuid ='506add39-794f-11e8-9bcd-74e5f916c5ec';
select encounter_type_id into @regEncounterId from encounter_type et where uuid = '873f968a-73a8-4f9c-ac78-9f4778b751b6';

DROP TABLE IF EXISTS ces_patients;
CREATE TEMPORARY TABLE ces_patients (
patient_id int, 
person_uuid char(38),
emr_id varchar(30),
first_name varchar(255),
middle_name varchar(255),
last_name varchar(255),
reg_location varchar(30),
reg_date date,
dob date,
age_in_years int,
gender char(1),
state varchar(50),
municipilty varchar(50),
localidad varchar(50),
migrant bit,
Indigenous bit,
Disability bit,
education bit,
active_case_finding bit,
civil_status varchar(50),
occupation varchar(50),
dead bit,
date_of_death date,
cause_of_Death varchar(50),
PHD_GAD_Score bit,
PHD_GAD_DATE date,
recent_height double,
recent_weight double,
recent_bmi double,
last_enc_date date,
last_enc_type varchar(50)
);

-- ################################# Views Updates ##################################################################
drop table if exists first_enc;
CREATE temporary table first_enc AS
		SELECT patient_id, min(encounter_datetime) encounter_datetime
		FROM encounter e 
		WHERE encounter_type= @regEncounterId 
		AND voided = 0
		GROUP BY patient_id ;
create index first_enc_pd on first_enc(patient_id, encounter_datetime);
	
drop table if exists reg_enc_details;
CREATE  temporary table reg_enc_details AS 
	SELECT DISTINCT e.patient_id, e.encounter_datetime  , e.encounter_id,e.encounter_type ,l.name 
        FROM encounter e INNER JOIN first_enc X ON X.patient_id =e.patient_id AND X.encounter_datetime=e.encounter_datetime
		left outer JOIN location l ON l.location_id =e.location_id 
		WHERE encounter_type=@regEncounterId 
		AND e.voided = 0;
create index reg_enc_details_ei on reg_enc_details(encounter_id);

-- one registration encounter per patient when several share the first date
drop table if exists first_reg_enc;
CREATE temporary table first_reg_enc AS
		SELECT patient_id, min(encounter_id) encounter_id
		FROM reg_enc_details
		GROUP BY patient_id;
create index first_reg_enc_p on first_reg_enc(patient_id);

drop table if exists last_enc;
CREATE temporary table last_enc AS
		SELECT patient_id , max(encounter_id) encounter_id
		FROM encounter e 
		WHERE voided = 0
		GROUP BY patient_id;

drop table if exists last_enc_details;
CREATE temporary table last_enc_details AS 
	SELECT e.patient_id, e.encounter_datetime  , e.encounter_type ,et.name  
        FROM encounter e inner join last_enc X ON X.patient_id =e.patient_id AND X.encounter_id=e.encounter_id
		left outer JOIN encounter_type et  ON e.encounter_type  =et.encounter_type_id;
create index last_enc_details_p on last_enc_details(patient_id);
	
	
SELECT concept_id INTO @civil_status FROM concept WHERE uuid='3cd6df26-26fe-102b-80cb-0017a47871b2';
SELECT concept_id INTO @occupation FROM concept WHERE uuid='3cd97286-26fe-102b-80cb-0017a47871b2';
SELECT concept_id INTO @case_finding FROM concept WHERE uuid='2011a523-43c8-4b3f-a99b-1bee1ca7b4d5';
SELECT concept_id INTO @education FROM concept WHERE uuid='159400AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @disability FROM concept WHERE uuid='162558AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @walk_disability FROM concept WHERE uuid='122936AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
SELECT concept_id INTO @Indigenous FROM concept WHERE uuid='106bdbef-3d87-4349-86d0-70dacc9c1d7b';
SELECT concept_id INTO @Immigrant FROM concept WHERE uuid='6f526898-070c-442b-8873-94806e19821a';

select concept_from_mapping('PIH','1065') into @yes;
select concept_from_mapping('PIH','1066') into @no;

drop table if exists patient_flag;
CREATE temporary table patient_flag AS 
		SELECT person_id , 
		CAST(NULL AS CHAR(255)) civil_status,
		CAST(NULL AS CHAR(255)) occupation,
		max(CASE WHEN concept_id = @case_finding THEN (CASE WHEN value_coded=@yes THEN TRUE WHEN value_coded=@no THEN FALSE END)  ELSE NULL END) case_finding,
		max(CASE WHEN concept_id =@education THEN 
		              (CASE WHEN value_coded=@yes THEN TRUE
		              		WHEN value_coded=@no THEN FALSE END) 
		         else null end) as education,
		max(CASE WHEN (concept_id =@disability  OR concept_id =@walk_disability) THEN  
					(CASE WHEN value_coded=@yes THEN TRUE  
						  WHEN value_coded=@no THEN FALSE END)
		     else null end) as disability,
		max(CASE WHEN concept_id =@Indigenous THEN 
		       (CASE WHEN value_coded=@yes THEN TRUE 
		             WHEN value_coded=@no THEN FALSE END) 
		     ELSE NULL END) as  Indigenous,
		max(CASE WHEN concept_id =@Immigrant THEN  
		          (CASE WHEN value_coded=@yes THEN TRUE 
		          		WHEN value_coded=@no THEN FALSE END)  ELSE NULL END) as Immigrant

		FROM obs o 
		WHERE -- person_id =33476 AND encounter_id =261665
		encounter_id IN (SELECT encounter_id FROM reg_enc_details)
		AND voided = 0
		GROUP BY person_id;
create index patient_flag_pi on patient_flag(person_id);

-- civil status and occupation: the latest entered answer (highest obs_id)
drop temporary table if exists temp_flag_latest;
create temporary table temp_flag_latest
SELECT person_id, concept_id, max(obs_id) obs_id
FROM obs
WHERE encounter_id IN (SELECT encounter_id FROM reg_enc_details)
AND voided = 0
AND concept_id IN (@civil_status, @occupation)
GROUP BY person_id, concept_id;
create index temp_flag_latest_pc on temp_flag_latest(person_id, concept_id);

UPDATE patient_flag f
INNER JOIN temp_flag_latest l ON l.person_id = f.person_id AND l.concept_id = @civil_status
INNER JOIN obs o ON o.obs_id = l.obs_id
SET f.civil_status = concept_name(o.value_coded,'es');

UPDATE patient_flag f
INNER JOIN temp_flag_latest l ON l.person_id = f.person_id AND l.concept_id = @occupation
INNER JOIN obs o ON o.obs_id = l.obs_id
SET f.occupation = concept_name(o.value_coded,'es');


SELECT concept_id INTO @height FROM concept WHERE uuid='3ce93cf2-26fe-102b-80cb-0017a47871b2';
drop table if exists last_patient_height;
CREATE temporary table last_patient_height AS 
SELECT o2.person_id , o2.obs_id , o2.value_numeric AS height  FROM obs o2 
		INNER JOIN (
			SELECT max(obs_id) obs_id
			FROM obs o 
			WHERE concept_id =@height AND NOT value_numeric IS NULL AND voided = 0
			GROUP BY person_id 
		) latest ON latest.obs_id = o2.obs_id;
create index last_patient_height_pi on last_patient_height(person_id);
	
SELECT concept_id INTO @weight FROM concept WHERE uuid='3ce93b62-26fe-102b-80cb-0017a47871b2';
drop table if exists last_patient_weight;
CREATE temporary table last_patient_weight AS 
SELECT o2.person_id , o2.obs_id , o2.value_numeric AS weight   FROM obs o2 
		INNER JOIN (
			SELECT max(obs_id) obs_id
			FROM obs o 
			WHERE  concept_id =@weight AND NOT value_numeric IS NULL AND voided = 0
			GROUP BY person_id 
		) latest ON latest.obs_id = o2.obs_id;
create index last_patient_weight_pi on last_patient_weight(person_id);
	
SELECT concept_id INTO @phq2 FROM concept WHERE uuid='29e259af-6db2-4a16-abd9-86c55e2b9036';
SELECT concept_id INTO @gad2 FROM concept WHERE uuid='bb6c715b-0efb-4f18-97c4-6a12cba13374';
drop table if exists last_patient_score;
create temporary table last_patient_score AS 
SELECT o2.person_id , o2.obs_id , o2.encounter_id,  o2.value_numeric AS score   FROM obs o2 
		INNER JOIN (
			SELECT max(obs_id) obs_id
			FROM obs o 
			WHERE  concept_id IN (@phq2,@gad2) AND voided = 0
			GROUP BY person_id 
		) latest ON latest.obs_id = o2.obs_id;
create index last_patient_score_pi on last_patient_score(person_id);
	
-- unused objects that earlier versions created in the source database
drop view if exists last_patient_score_date;
drop view if exists first_enc;
drop table if exists first_enc_details;

-- ################################# Insert patients data ##############################################################
-- the identifier patient_identifier() would return: preferred, then latest created
INSERT INTO ces_patients (patient_id,emr_id)
SELECT p.patient_id, 
	(SELECT pid.identifier FROM patient_identifier pid
	 WHERE pid.patient_id =p.patient_id
	 and pid.identifier_type = @identifier_type
	 and pid.voided=0
	 ORDER BY pid.preferred desc, pid.date_created desc, pid.patient_identifier_id desc LIMIT 1)
FROM patient p INNER JOIN (
	SELECT DISTINCT patient_id FROM patient_identifier
	WHERE identifier_type = @identifier_type
	and voided=0
) x ON x.patient_id =p.patient_id
WHERE p.voided = 0;

create index ces_patients_vi on ces_patients(patient_id);


-- ################################# first encounter date and location ##############################################################
	
UPDATE ces_patients cp 
  INNER JOIN first_reg_enc f ON f.patient_id =cp.patient_id
  INNER JOIN reg_enc_details x ON x.encounter_id =f.encounter_id
SET cp.reg_location = x.name,-- loc_registered(cp.patient_id),
   cp.reg_date = cast(x.encounter_datetime AS date); --  registration_date(cp.patient_id) ;

-- ################################# last encounter date and location ##############################################################
	
UPDATE ces_patients cp 
INNER JOIN (SELECT patient_id, encounter_datetime, name FROM last_enc_details) x
ON cp.patient_id =x.patient_id 
SET cp.last_enc_type  = x.name,
	   cp.last_enc_date = cast(x.encounter_datetime AS date);

-- ######################## personal details ################################################################################
UPDATE ces_patients cp 
INNER JOIN (
	SELECT DISTINCT p2.person_id, 
	uuid,
	birthdate, 
	DATE_FORMAT(FROM_DAYS(DATEDIFF(NOW(), birthdate)), "%Y")+0 age_in_years,
	gender,
	dead death,
	cause_of_death,death_date 
	FROM person p2
) x ON cp.patient_id =x.person_id
SET cp.dob = x.birthdate,
	cp.person_uuid = x.uuid,
	cp.age_in_years = x.age_in_years,
	cp.gender =x.gender,
	cp.dead =x.death,
	cp.date_of_death =x.death_date,
	cp.cause_of_Death =concept_name(x.cause_of_death,'en');


-- each patient's address and name, picked once (as person_given_name() etc.)
drop temporary table if exists temp_address_name;
create temporary table temp_address_name (patient_id int, person_address_id int, person_name_id int);
insert into temp_address_name (patient_id, person_address_id, person_name_id)
select cp.patient_id,
	(SELECT person_address_id
	FROM person_address
	WHERE voided=0
	AND person_id = cp.patient_id
	order by preferred desc, date_created desc, person_address_id desc limit 1),
	(SELECT person_name_id
	FROM person_name
	WHERE voided=0
	AND person_id = cp.patient_id
	order by preferred desc, date_created desc, person_name_id desc limit 1)
from ces_patients cp;
create index temp_address_name_pi on temp_address_name(patient_id);

UPDATE ces_patients cp
INNER JOIN temp_address_name t ON t.patient_id = cp.patient_id
LEFT JOIN person_address a ON a.person_address_id = t.person_address_id
LEFT JOIN person_name n ON n.person_name_id = t.person_name_id
SET cp.municipilty = a.county_district,
	cp.state = a.state_province,
	cp.localidad = a.city_village,
	cp.first_name = n.given_name,
	cp.middle_name = n.middle_name,
	cp.last_name = n.family_name;

-- ---------------------------- civil_status and other regsteration flags -------------------------------------------

-- UPDATE ces_patients cp 
-- SET cp.Indigenous = (
--  SELECT Indigenous
--  FROM patient_flag_ind 
--  WHERE person_id=cp.patient_id);

UPDATE ces_patients cp 
inner join patient_flag tmp on tmp.person_id=cp.patient_id
SET cp.Indigenous = tmp.Indigenous,
cp.Disability=tmp.disability,
cp.civil_status=tmp.civil_status,
cp.occupation=tmp.occupation,
cp.active_case_finding=tmp.case_finding,
cp.migrant=tmp.Immigrant,
cp.education=tmp.education;

-- UPDATE ces_patients cp 
-- SET cp.Disability = (SELECT disability FROM patient_flag WHERE person_id=cp.patient_id);
-- 
-- UPDATE ces_patients cp 
-- SET cp.civil_status = (SELECT civil_status FROM patient_flag WHERE person_id=cp.patient_id);


-- UPDATE ces_patients cp 
-- SET cp.occupation = (SELECT occupation FROM patient_flag WHERE person_id=cp.patient_id);

-- UPDATE ces_patients cp 
-- SET cp.active_case_finding = (SELECT case_finding FROM patient_flag WHERE person_id=cp.patient_id);

-- UPDATE ces_patients cp 
-- SET cp.migrant = (SELECT Immigrant FROM patient_flag WHERE person_id=cp.patient_id);

-- UPDATE ces_patients cp 
-- SET cp.education = (SELECT education FROM patient_flag WHERE person_id=cp.patient_id);

-- ################## update height and wegiht ###############################################################################
-- UPDATE ces_patients cp
-- SET cp.recent_height = (
-- SELECT height
-- FROM last_patient_height
-- WHERE person_id =cp.patient_id 
-- );

UPDATE ces_patients cp 
inner join last_patient_height tmp on tmp.person_id=cp.patient_id
SET cp.recent_height = tmp.height;


-- UPDATE ces_patients cp
-- SET cp.recent_weight = (
-- SELECT weight 
-- FROM last_patient_weight 
-- WHERE person_id =cp.patient_id 
-- );

UPDATE ces_patients cp 
inner join last_patient_weight tmp on tmp.person_id=cp.patient_id
SET cp.recent_weight = tmp.weight;

drop table if exists patient_bmi;
CREATE TEMPORARY TABLE patient_bmi AS 
	SELECT patient_id ,CASE WHEN cp2.recent_height IS NULL THEN NULL ELSE (cp2.recent_weight/NULLIF((cp2.recent_height/100) * (cp2.recent_height/100), 0))END AS bmi
	FROM ces_patients cp2;
create index patient_bmi_p on patient_bmi(patient_id);

-- UPDATE ces_patients cp 
-- SET cp.recent_bmi = (
-- 	SELECT round(bmi,2)
-- 	FROM patient_bmi
-- 	WHERE patient_id = cp.patient_id 
-- );

UPDATE ces_patients cp 
inner join patient_bmi tmp on tmp.patient_id=cp.patient_id
SET cp.recent_bmi = round(tmp.bmi,2);

-- ################## score value and date ###############################################################################

UPDATE ces_patients cp
LEFT JOIN last_patient_score le ON le.person_id =cp.patient_id
LEFT JOIN encounter e ON le.person_id =e.patient_id AND le.encounter_id =e.encounter_id
SET cp.PHD_GAD_Score = CASE WHEN le.score IS NOT NULL THEN TRUE ELSE FALSE END,
	cp.PHD_GAD_DATE = CAST(e.encounter_datetime AS date);



-- ######################### Final Select ###################################################################################

SELECT
CONCAT(@partition,'-',emr_id) "emr_id",
CONCAT(IFNULL(first_name,''), ' ',IF(middle_name is null,'',CONCAT('''',middle_name,''''))) "first_middle_name", 
last_name,
person_uuid,
reg_location,
reg_date,
dob,
age_in_years,
gender,
state,
municipilty,
localidad,
migrant,
Indigenous,
Disability,
education,
active_case_finding,
civil_status,
occupation,
dead,
date_of_death,
cause_of_Death,
PHD_GAD_Score,
PHD_GAD_DATE,
recent_height,
recent_weight,
recent_bmi,
last_enc_date,
last_enc_type
FROM ces_patients
where reg_date is not null;
