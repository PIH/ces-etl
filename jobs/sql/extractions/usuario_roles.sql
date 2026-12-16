SET sql_safe_updates = 0;

DROP TEMPORARY TABLE IF EXISTS temp_user_roles;

CREATE TEMPORARY TABLE temp_user_roles (
    user_id             int,
    username            varchar(50),
    first_name          varchar(50),
    last_name           varchar(50),
    role_type           varchar(50),
    role_value          varchar(255),
    account_enabled     bit,
    created_date        datetime,
    created_by          varchar(50),
    last_login_date     datetime,
    num_logins_recorded int
);

INSERT INTO temp_user_roles(user_id, role_type, role_value)
SELECT      ur.user_id, 'Application Role', substring_index(ur.role, 'Application Role: ', -1)
FROM        user_role ur
WHERE       ur.role like 'Application Role: %'
;

INSERT INTO temp_user_roles(user_id, role_type, role_value)
SELECT      ur.user_id, 'Privilege Level', substring_index(ur.role, 'Privilege Level: ', -1)
FROM        user_role ur
WHERE       ur.role like 'Privilege Level: %'
;

INSERT INTO temp_user_roles(user_id, role_type, role_value)
SELECT      ur.user_id, 'Privilege Level', ur.role
FROM        user_role ur
WHERE       ur.role not like 'Application Role: %' and ur.role not like 'Privilege Level: %'
;

-- provider type: the role name once per role, as provider_role_name() reads provider_role or
-- providermanagement_provider_role, whichever exists, which a join can't do (P6)
DROP TEMPORARY TABLE IF EXISTS temp_provider_role_names;
CREATE TEMPORARY TABLE temp_provider_role_names (provider_role_id int primary key, provider_type varchar(255));
INSERT INTO temp_provider_role_names (provider_role_id)
SELECT DISTINCT provider_role_id FROM provider WHERE provider_role_id is not null;
UPDATE temp_provider_role_names r SET r.provider_type = provider_role_name(r.provider_role_id);

INSERT INTO temp_user_roles(user_id, role_type, role_value)
SELECT      u.user_id, 'Provider Type', r.provider_type
FROM        provider p
INNER JOIN  users u on u.person_id = p.person_id
LEFT JOIN   temp_provider_role_names r on r.provider_role_id = p.provider_role_id
;

CREATE INDEX temp_user_roles_u ON temp_user_roles(user_id);

-- username as username() gives it (the username, else the system id); first and last name as
-- person_given_name() and person_family_name() pick them (non-voided, preferred first, then the latest
-- created), once per user from an indexed copy of the users' names rather than a lookup per role (P6)
DROP TEMPORARY TABLE IF EXISTS temp_role_user_names;
CREATE TEMPORARY TABLE temp_role_user_names (index (person_id, preferred, date_created, person_name_id))
SELECT      pn.person_id, pn.preferred, pn.date_created, pn.person_name_id
FROM        person_name pn
INNER JOIN  (SELECT DISTINCT u.person_id FROM users u
             INNER JOIN (SELECT DISTINCT user_id FROM temp_user_roles) r ON r.user_id = u.user_id) x
            ON x.person_id = pn.person_id
WHERE       pn.voided = 0;

DROP TEMPORARY TABLE IF EXISTS temp_role_user_name_pick;
CREATE TEMPORARY TABLE temp_role_user_name_pick (person_id int primary key, person_name_id int);
INSERT INTO temp_role_user_name_pick (person_id, person_name_id)
SELECT      x.person_id,
            (SELECT n.person_name_id FROM temp_role_user_names n WHERE n.person_id = x.person_id
             ORDER BY n.preferred desc, n.date_created desc, n.person_name_id desc LIMIT 1)
FROM        (SELECT DISTINCT u.person_id FROM users u
             INNER JOIN (SELECT DISTINCT user_id FROM temp_user_roles) r ON r.user_id = u.user_id) x;

UPDATE temp_user_roles ur
INNER JOIN users u on ur.user_id = u.user_id
LEFT JOIN users c on c.user_id = u.creator
LEFT JOIN temp_role_user_name_pick k on k.person_id = u.person_id
LEFT JOIN person_name n on n.person_name_id = k.person_name_id
SET
    ur.username = ifnull(u.username, u.system_id),
    ur.first_name = n.given_name,
    ur.last_name = n.family_name,
    ur.account_enabled = if(u.retired, false, true),
    ur.created_date = u.date_created,
    ur.created_by = ifnull(c.username, c.system_id)
;

-- last login and number of logins, from one grouped pass over the log rather than a lookup per user (P6),
-- as user_latest_login() and user_num_logins()
DROP TEMPORARY TABLE IF EXISTS temp_user_login_summary;
CREATE TEMPORARY TABLE temp_user_login_summary
SELECT user_id, max(event_datetime) last_login_date, count(*) num_logins
FROM authentication_event_log
WHERE event_type = 'LOGIN_SUCCEEDED'
GROUP BY user_id;
CREATE INDEX temp_user_login_summary_u ON temp_user_login_summary(user_id);

UPDATE temp_user_roles ur
LEFT JOIN temp_user_login_summary l ON l.user_id = ur.user_id
SET ur.last_login_date = l.last_login_date,
    ur.num_logins_recorded = ifnull(l.num_logins, 0);

ALTER TABLE temp_user_roles DROP COLUMN user_id;

-- Select all out of table
SELECT * FROM temp_user_roles;