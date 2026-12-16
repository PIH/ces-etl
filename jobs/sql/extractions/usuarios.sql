SET sql_safe_updates = 0;

DROP TEMPORARY TABLE IF EXISTS temp_users;

CREATE TEMPORARY TABLE temp_users (
    user_id             int,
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

INSERT INTO temp_users(user_id, username, first_name, last_name, account_enabled, created_date, created_by, provider_type, email)
SELECT      u.user_id,
            username(u.user_id),
            person_given_name(u.person_id),
            person_family_name(u.person_id),
            if(u.retired, false, true),
            u.date_created,
            username(u.creator),
            -- one provider per user: a non-retired one first, then the latest created (highest provider_id)
            (select provider_role_name(p.provider_role_id) from provider p where p.person_id = u.person_id
             order by p.retired, p.provider_id desc limit 1),
            u.email
FROM        users u
;

CREATE INDEX temp_users_u ON temp_users(user_id);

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
UPDATE temp_users u SET u.mfa_status = user_property_value(u.user_id, 'authentication.secondaryType', 'disabled');
UPDATE temp_users u SET u.mfa_status = 'question' where u.mfa_status = 'secret';
UPDATE temp_users u SET u.mfa_status = 'authenticator' where u.mfa_status = 'totp';

ALTER TABLE temp_users DROP COLUMN user_id;

-- Select all out of table
SELECT * FROM temp_users;