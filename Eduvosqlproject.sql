-- eduvos_project1_sql_script.sql
-- SQL script for Eduvos academic records system (MySQL)
-- Author: Asiphile Mcebula
-- Date: 2025-08-11
-- Purpose: Creates database, tables, sample data, procedures, functions, triggers, views, and example usage.

-- ==============================
-- 0. Safety / Setup
-- ==============================
SET @@session.sql_mode = 'STRICT_ALL_TABLES';
DROP DATABASE IF EXISTS eduvos;
CREATE DATABASE eduvos CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE eduvos;

-- ==============================
-- 1. Tables
-- ==============================

-- student: stores general student details
CREATE TABLE student (
  student_id INT AUTO_INCREMENT PRIMARY KEY,
  student_number VARCHAR(20) NOT NULL UNIQUE,
  first_name VARCHAR(50) NOT NULL,
  last_name VARCHAR(50) NOT NULL,
  city VARCHAR(50) NOT NULL,
  email VARCHAR(100) UNIQUE,
  phone VARCHAR(20),
  CHECK (CHAR_LENGTH(first_name) > 0),
  CHECK (CHAR_LENGTH(last_name) > 0)
) ENGINE=InnoDB;

-- module: stores module details
CREATE TABLE module (
  module_id INT AUTO_INCREMENT PRIMARY KEY,
  module_code VARCHAR(20) NOT NULL UNIQUE,
  module_name VARCHAR(100) NOT NULL,
  credits INT NOT NULL CHECK (credits BETWEEN 0 AND 60)
) ENGINE=InnoDB;

-- student_module: enrolment table (ensures only enrolled students can get exam records)
CREATE TABLE student_module (
  student_module_id INT AUTO_INCREMENT PRIMARY KEY,
  student_id INT NOT NULL,
  module_id INT NOT NULL,
  enrol_date DATE NOT NULL DEFAULT (CURDATE()),
  UNIQUE KEY ux_student_module (student_id, module_id),
  FOREIGN KEY (student_id) REFERENCES student(student_id) ON DELETE CASCADE,
  FOREIGN KEY (module_id) REFERENCES module(module_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- exam: stores exam marks and dates
CREATE TABLE exam (
  exam_id INT AUTO_INCREMENT PRIMARY KEY,
  student_id INT NOT NULL,
  module_id INT NOT NULL,
  exam_date DATE NOT NULL,
  mark DECIMAL(5,2) NOT NULL CHECK (mark >= 0 AND mark <= 100),
  entered_by VARCHAR(100),
  entered_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_exam_student FOREIGN KEY (student_id) REFERENCES student(student_id) ON DELETE CASCADE,
  CONSTRAINT fk_exam_module FOREIGN KEY (module_id) REFERENCES module(module_id) ON DELETE CASCADE,
  UNIQUE KEY ux_student_module_examdate (student_id, module_id, exam_date)
) ENGINE=InnoDB;

-- module_stats: aggregated stats per module (one row per module per snapshot)
CREATE TABLE module_stats (
  stats_id INT AUTO_INCREMENT PRIMARY KEY,
  module_id INT NOT NULL,
  snapshot_date DATE NOT NULL DEFAULT (CURDATE()),
  total_attempts INT NOT NULL DEFAULT 0,
  distinctions INT NOT NULL DEFAULT 0,
  fails INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (module_id) REFERENCES module(module_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- exam_audit: previous marks of students are logged here
CREATE TABLE exam_audit (
  audit_id INT AUTO_INCREMENT PRIMARY KEY,
  exam_id INT,
  student_id INT,
  module_id INT,
  old_mark DECIMAL(5,2),
  new_mark DECIMAL(5,2),
  changed_by VARCHAR(100),
  changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  change_type VARCHAR(20), -- 'UPDATE' or 'INSERT'
  FOREIGN KEY (exam_id) REFERENCES exam(exam_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- top_performers: details of top performing students
CREATE TABLE top_performers (
  top_id INT AUTO_INCREMENT PRIMARY KEY,
  exam_id INT,
  student_id INT,
  module_id INT,
  mark DECIMAL(5,2),
  recorded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  note VARCHAR(255),
  FOREIGN KEY (exam_id) REFERENCES exam(exam_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ==============================
-- 2. Sample Data
-- ==============================

-- students
INSERT INTO student (student_number, first_name, last_name, city, email, phone) VALUES
('S2025001','Asiphile','Mcebula','Cape Town','asiphile@example.com','+27-71-000-0001'),
('S2025002','Baloyi','Musa','Johannesburg','baloyi@example.com','+27-71-000-0002'),
('S2025003','Thato','Makeke','Durban','thato@example.com','+27-71-000-0003'),
('S2025004','Lwazi','Lumkiso','Pretoria','lwazi@example.com','+27-71-000-0004'),
('S2025005','Oratile','Louw','Cape Town','oratile@example.com','+27-71-000-0005');

-- modules
INSERT INTO module (module_code, module_name, credits) VALUES
('DBS101','Database Systems I',15),
('PRG201','Object Oriented Programming',20),
('MAT101','Mathematics I',10);

-- enrollments (student_module)
INSERT INTO student_module (student_id, module_id, enrol_date) VALUES
(1,1,'2025-02-01'),
(1,2,'2025-02-01'),
(2,1,'2025-02-05'),
(3,3,'2025-03-01'),
(4,1,'2025-02-10'),
(5,1,'2025-02-10');

-- exams: some valid and some intentionally invalid (for testing sp_Insert_Exam_With_Validation)
INSERT INTO exam (student_id, module_id, exam_date, mark, entered_by) VALUES
(1,1,'2025-07-01',85.00,'admin'),
(1,2,'2025-07-03',78.50,'admin'),
(2,1,'2025-07-01',48.00,'admin'),
(3,3,'2025-07-02',92.00,'admin'),
(4,1,'2025-07-01',66.50,'admin'),
(5,1,'2025-07-01',91.00,'admin');

-- Note: intentionally do NOT insert an exam for student 2 in module 3 (not enrolled)

-- ==============================
-- 3. Stored Procedures and Functions
-- ==============================

-- sp_Populate_Module_Stats(): uses a cursor to loop through modules and calculate totals
DELIMITER $$
CREATE PROCEDURE sp_Populate_Module_Stats()
BEGIN
  DECLARE done INT DEFAULT FALSE;
  DECLARE v_module_id INT;
  DECLARE cur CURSOR FOR SELECT module_id FROM module;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

  START TRANSACTION;

  OPEN cur;
  module_loop: LOOP
    FETCH cur INTO v_module_id;
    IF done THEN
      LEAVE module_loop;
    END IF;

    -- aggregate counts for this module
    INSERT INTO module_stats (module_id, snapshot_date, total_attempts, distinctions, fails)
    SELECT m.module_id, CURDATE(),
           COUNT(e.exam_id) AS total_attempts,
           SUM(CASE WHEN e.mark >= 80 THEN 1 ELSE 0 END) AS distinctions,
           SUM(CASE WHEN e.mark < 50 THEN 1 ELSE 0 END) AS fails
    FROM module m
    LEFT JOIN exam e ON e.module_id = m.module_id
    WHERE m.module_id = v_module_id
    GROUP BY m.module_id
    ON DUPLICATE KEY UPDATE
      snapshot_date = VALUES(snapshot_date),
      total_attempts = VALUES(total_attempts),
      distinctions = VALUES(distinctions),
      fails = VALUES(fails);

  END LOOP module_loop;

  CLOSE cur;
  COMMIT;
END$$
DELIMITER ;

-- sp_Exam_Stats(): scan all marks and return summary report
DELIMITER $$
CREATE PROCEDURE sp_Exam_Stats()
BEGIN
  SELECT
    COUNT(*) AS total_exams,
    SUM(CASE WHEN mark >= 80 THEN 1 ELSE 0 END) AS distinctions,
    SUM(CASE WHEN mark >= 50 THEN 1 ELSE 0 END) - SUM(CASE WHEN mark >= 80 THEN 1 ELSE 0 END) AS passed,
    SUM(CASE WHEN mark < 50 THEN 1 ELSE 0 END) AS failed
  FROM exam;
END$$
DELIMITER ;

-- sp_Insert_Exam_With_Validation(): inserts exam only if student is enrolled; uses transaction, isolation, savepoints, locks
DELIMITER $$
CREATE PROCEDURE sp_Insert_Exam_With_Validation(
  IN in_student_id INT,
  IN in_module_id INT,
  IN in_exam_date DATE,
  IN in_mark DECIMAL(5,2),
  IN in_entered_by VARCHAR(100)
)
BEGIN
  -- Set isolation level for this session
  SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
  START TRANSACTION;

  -- Obtain a shared lock on student_module to avoid dirty reads during check
  SELECT * FROM student_module WHERE student_id = in_student_id AND module_id = in_module_id FOR UPDATE;

  SAVEPOINT sp_check_enrolment;

  -- check enrolment
  IF NOT EXISTS (SELECT 1 FROM student_module WHERE student_id = in_student_id AND module_id = in_module_id) THEN
    ROLLBACK TO SAVEPOINT sp_check_enrolment;
    -- Log into audit that an attempted insert was blocked
    INSERT INTO exam_audit (exam_id, student_id, module_id, old_mark, new_mark, changed_by, change_type)
    VALUES (NULL, in_student_id, in_module_id, NULL, in_mark, in_entered_by, 'BLOCKED_INSERT_NOT_ENROLLED');

    ROLLBACK; -- rollback whole transaction
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student is not enrolled in this module. Insert rolled back.';
  ELSE
    -- Additional verification logic example: mark must be between 0 and 100 (enforced by CHECK) and no duplicate exam on same date
    SAVEPOINT sp_before_insert;
    IF EXISTS (SELECT 1 FROM exam WHERE student_id = in_student_id AND module_id = in_module_id AND exam_date = in_exam_date) THEN
      ROLLBACK TO SAVEPOINT sp_before_insert;
      ROLLBACK;
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Exam already exists for this student/module/date.';
    ELSE
      -- perform insert
      INSERT INTO exam (student_id, module_id, exam_date, mark, entered_by) VALUES (in_student_id, in_module_id, in_exam_date, in_mark, in_entered_by);

      -- optional integrity checks after insert (e.g., verify mark stored correctly)
      SAVEPOINT sp_after_insert;

      -- commit only if everything ok
      COMMIT;
    END IF;
  END IF;

END$$
DELIMITER ;

-- sp_Distinctions_Per_Module(): number of distinctions per module
DELIMITER $$
CREATE PROCEDURE sp_Distinctions_Per_Module()
BEGIN
  SELECT m.module_id, m.module_code, m.module_name, 
         COUNT(e.exam_id) AS distinctions
  FROM module m
  LEFT JOIN exam e ON e.module_id = m.module_id AND e.mark >= 80
  GROUP BY m.module_id, m.module_code, m.module_name;
END$$
DELIMITER ;

-- fn_Top_Student_Last30Days(): returns module name and average mark of the best-performing module over past 30 days
DELIMITER $$
CREATE FUNCTION fn_Top_Student_Last30Days()
RETURNS VARCHAR(255)
DETERMINISTIC
BEGIN
  DECLARE v_module_id INT;
  DECLARE v_module_name VARCHAR(255);
  DECLARE v_avg DECIMAL(6,2);
  DECLARE v_result VARCHAR(255);

  SELECT m.module_id, m.module_name, AVG(e.mark) AS avg_mark
  INTO v_module_id, v_module_name, v_avg
  FROM module m
  JOIN exam e ON e.module_id = m.module_id
  WHERE e.exam_date >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
  GROUP BY m.module_id, m.module_name
  ORDER BY avg_mark DESC
  LIMIT 1;

  IF v_module_id IS NULL THEN
    SET v_result = 'No exams in last 30 days';
  ELSE
    SET v_result = CONCAT(v_module_name, ' : ', FORMAT(v_avg,2));
  END IF;
  RETURN v_result;
END$$
DELIMITER ;

-- ==============================
-- 4. Triggers
-- ==============================

-- trg_exam_before_update: BEFORE UPDATE should log previous and new marks in exam_audit
DELIMITER $$
CREATE TRIGGER trg_exam_before_update
BEFORE UPDATE ON exam
FOR EACH ROW
BEGIN
  -- Insert audit entry for update
  INSERT INTO exam_audit (exam_id, student_id, module_id, old_mark, new_mark, changed_by, change_type)
  VALUES (OLD.exam_id, OLD.student_id, OLD.module_id, OLD.mark, NEW.mark, USER(), 'UPDATE');
END$$
DELIMITER ;

-- trg_exam_after_insert: AFTER INSERT should log insertions of high scores (>90) into top_performers
DELIMITER $$
CREATE TRIGGER trg_exam_after_insert
AFTER INSERT ON exam
FOR EACH ROW
BEGIN
  IF NEW.mark > 90 THEN
    INSERT INTO top_performers (exam_id, student_id, module_id, mark, note)
    VALUES (NEW.exam_id, NEW.student_id, NEW.module_id, NEW.mark, 'High score inserted');
  END IF;

  -- Also log the insert into exam_audit for traceability
  INSERT INTO exam_audit (exam_id, student_id, module_id, old_mark, new_mark, changed_by, change_type)
  VALUES (NEW.exam_id, NEW.student_id, NEW.module_id, NULL, NEW.mark, USER(), 'INSERT');
END$$
DELIMITER ;

-- ==============================
-- 5. Views
-- ==============================

-- vw_status: Showing student_id, module_id, and current status (Pass, Fail, Distinction).
-- This view is updatable if we select direct columns from exam (we include primary key)
CREATE OR REPLACE VIEW vw_status AS
SELECT
  e.exam_id,
  e.student_id,
  e.module_id,
  e.mark,
  CASE
    WHEN e.mark >= 80 THEN 'Distinction'
    WHEN e.mark >= 50 THEN 'Pass'
    ELSE 'Fail'
  END AS status
FROM exam e;

-- vw_student_info: updatable view for student basic info (example of second updatable view)
CREATE OR REPLACE VIEW vw_student_info AS
SELECT student_id, student_number, first_name, last_name, city, email, phone
FROM student;

-- vw_avg_marks_by_city: Summarising average performance per city.
CREATE OR REPLACE VIEW vw_avg_marks_by_city AS
SELECT s.city, COUNT(e.exam_id) AS exams_count, AVG(e.mark) AS avg_mark
FROM student s
JOIN exam e ON e.student_id = s.student_id
GROUP BY s.city;

-- Grant SELECT on views to public for demo (adjust in real environment)
-- GRANT SELECT ON vw_status TO 'some_user'@'%';

-- ==============================
-- 6. Example Usage Queries (for marking / testing)
-- ==============================

-- Run exam stats
CALL sp_Exam_Stats();

-- Populate module stats
CALL sp_Populate_Module_Stats();
SELECT * FROM module_stats;

-- List distinctions per module
CALL sp_Distinctions_Per_Module();

-- Top module in last 30 days
SELECT fn_Top_Student_Last30Days() AS top_module_last_30_days;

-- View status
SELECT * FROM vw_status LIMIT 50;

-- View averages by city
SELECT * FROM vw_avg_marks_by_city;

-- Attempt to insert an exam for a non-enrolled student (should fail and rollback)
-- Example: student_id 2 is not enrolled in module 3
-- CALL sp_Insert_Exam_With_Validation(2,3,'2025-07-05',65.00,'grader1');

-- Successful insert (student 1 enrolled in module 2)
-- CALL sp_Insert_Exam_With_Validation(1,2,'2025-07-15',88.50,'grader2');


-- ==============================
-- End of script
-- ==============================
