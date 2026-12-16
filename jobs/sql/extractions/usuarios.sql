SET sql_safe_updates = 0;

DROP TEMPORARY TABLE IF EXISTS temp_users;

CREATE TEMPORARY TABLE temp_users (
    user_id             int,
    person_id           int,
    username            varchar(50),
    first_name          varchar(50),
    last_name           varchar(50),
    email               varchar(500),
    account_enabled     bit,
    created_date        datetime,
    created_by          varchar(50),
    provider_type       varchar(255),
    last_login_date     datetime,
    num_logins_recorded int,
    mfa_status          varchar(50)
);

-- username as username() gives it: the username, else the system id
INSERT INTO temp_users(user_id, person_id, username, account_enabled, created_date, created_by, email)
SELECT      u.user_id,
            u.person_id,
            ifnull(u.username, u.system_id),
            if(u.retired, false, true),
            u.date_created,
            ifnull(c.username, c.system_id),
            u.email
FROM        users u
LEFT JOIN   users c on c.user_id = u.creator
;

CREATE INDEX temp_users_u ON temp_users(user_id);
CREATE INDEX temp_users_p ON temp_users(person_id);

-- first and last name as person_given_name() and person_family_name() pick them (non-voided, preferred first,
-- then the latest created), from an indexed copy of the users' names rather than a lookup per user (P6)
DROP TEMPORARY TABLE IF EXISTS temp_user_names;
CREATE TEMPORARY TABLE temp_user_names (index (person_id, preferred, date_created, person_name_id))
SELECT      pn.person_id, pn.preferred, pn.date_created, pn.person_name_id
FROM        person_name pn
INNER JOIN  (SELECT DISTINCT person_id FROM temp_users) u ON u.person_id = pn.person_id
WHERE       pn.voided = 0;

DROP TEMPORARY TABLE IF EXISTS temp_user_name_pick;
CREATE TEMPORARY TABLE temp_user_name_pick (person_id int primary key, person_name_id int);
INSERT INTO temp_user_name_pick (person_id, person_name_id)
SELECT      u.person_id,
            (SELECT n.person_name_id FROM temp_user_names n WHERE n.person_id = u.person_id
             ORDER BY n.preferred desc, n.date_created desc, n.person_name_id desc LIMIT 1)
FROM        (SELECT DISTINCT person_id FROM temp_users) u;

UPDATE temp_users t
INNER JOIN temp_user_name_pick k ON k.person_id = t.person_id
INNER JOIN person_name n ON n.person_name_id = k.person_name_id
SET t.first_name = n.given_name,
    t.last_name = n.family_name;

-- provider type: one provider per user, a non-retired one first, then the latest created (highest provider_id),
-- from an indexed copy of the users' providers; the role name once per role, as provider_role_name() reads
-- provider_role or providermanagement_provider_role, whichever exists, which a join can't do (P6)
DROP TEMPORARY TABLE IF EXISTS temp_user_providers;
CREATE TEMPORARY TABLE temp_user_providers (index (person_id, retired, provider_id))
SELECT      p.person_id, p.retired, p.provider_id, p.provider_role_id
FROM        provider p
INNER JOIN  (SELECT DISTINCT person_id FROM temp_users) u ON u.person_id = p.person_id;

DROP TEMPORARY TABLE IF EXISTS temp_user_provider_roles;
CREATE TEMPORARY TABLE temp_user_provider_roles (provider_role_id int primary key, provider_type varchar(255));
INSERT INTO temp_user_provider_roles (provider_role_id)
SELECT DISTINCT provider_role_id FROM temp_user_providers WHERE provider_role_id is not null;
UPDATE temp_user_provider_roles r SET r.provider_type = provider_role_name(r.provider_role_id);

UPDATE temp_users t
SET t.provider_type =
        (SELECT r.provider_type FROM temp_user_providers p
         LEFT JOIN temp_user_provider_roles r ON r.provider_role_id = p.provider_role_id
         WHERE p.person_id = t.person_id
         ORDER BY p.retired, p.provider_id desc LIMIT 1);

-- last login and number of logins, from one grouped pass over the log rather than a lookup per user (P6),
-- as user_latest_login() and user_num_logins()
DROP TEMPORARY TABLE IF EXISTS temp_user_login_summary;
CREATE TEMPORARY TABLE temp_user_login_summary
SELECT user_id, max(event_datetime) last_login_date, count(*) num_logins
FROM authentication_event_log
WHERE event_type = 'LOGIN_SUCCEEDED'
GROUP BY user_id;
CREATE INDEX temp_user_login_summary_u ON temp_user_login_summary(user_id);

UPDATE temp_users u
LEFT JOIN temp_user_login_summary l ON l.user_id = u.user_id
SET u.last_login_date = l.last_login_date,
    u.num_logins_recorded = ifnull(l.num_logins, 0);
-- mfa status as user_property_value() gives it: the property's value, else 'disabled' (user_property has one row
-- per user and property)
UPDATE temp_users u
LEFT JOIN user_property up ON up.user_id = u.user_id AND up.property = 'authentication.secondaryType'
SET u.mfa_status = if(up.property_value is null or up.property_value = '', 'disabled', up.property_value);
UPDATE temp_users u SET u.mfa_status = 'question' where u.mfa_status = 'secret';
UPDATE temp_users u SET u.mfa_status = 'authenticator' where u.mfa_status = 'totp';

ALTER TABLE temp_users DROP COLUMN user_id, DROP COLUMN person_id;

-- Select all out of table
SELECT * FROM temp_users;