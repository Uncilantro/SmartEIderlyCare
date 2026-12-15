CREATE TABLE IF NOT EXISTS mobile_sessions (
 digest TEXT PRIMARY KEY, account_id TEXT NOT NULL REFERENCES accounts(id), expires TEXT NOT NULL
);
CREATE TRIGGER IF NOT EXISTS invalidate_mobile AFTER UPDATE ON accounts
BEGIN DELETE FROM mobile_sessions WHERE account_id=NEW.id; END;
CREATE TABLE IF NOT EXISTS measurements (
 id TEXT PRIMARY KEY, elder_id TEXT NOT NULL REFERENCES elders(id),
 actor TEXT NOT NULL REFERENCES accounts(id), time TEXT NOT NULL,
 heart INTEGER, systolic INTEGER, diastolic INTEGER, oxygen INTEGER, temp REAL, glucose REAL
);
CREATE INDEX IF NOT EXISTS measurements_time ON measurements(elder_id,time DESC);
CREATE VIEW IF NOT EXISTS all_readings AS
 SELECT id,elder_id,time,heart,systolic,diastolic,oxygen,temp,NULL AS glucose FROM readings
 UNION ALL SELECT id,elder_id,time,heart,systolic,diastolic,oxygen,temp,glucose FROM measurements;
CREATE TABLE IF NOT EXISTS med_plans (
 id TEXT PRIMARY KEY, elder_id TEXT NOT NULL REFERENCES elders(id),
 actor TEXT NOT NULL REFERENCES accounts(id), name TEXT NOT NULL, dose TEXT NOT NULL,
 times TEXT NOT NULL, active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS med_taken (
 plan_id TEXT NOT NULL REFERENCES med_plans(id), day TEXT NOT NULL, slot TEXT NOT NULL,
 actor TEXT NOT NULL REFERENCES accounts(id), PRIMARY KEY(plan_id,day,slot)
);
CREATE TABLE IF NOT EXISTS mobile_requests (
  account_id TEXT NOT NULL REFERENCES accounts(id),
  elder_id TEXT NOT NULL REFERENCES elders(id),
  request_key TEXT NOT NULL,
  route TEXT NOT NULL,
  fingerprint TEXT NOT NULL,
  PRIMARY KEY(account_id,elder_id,request_key)
);
