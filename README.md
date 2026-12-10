README - Eduvos Academic Records System (MySQL)


1. Project Overview
This project implements a relational database system for managing academic records at Eduvos. The system supports student records, modules, enrolments, exams, and statistical reporting. It demonstrates the use of SQL features such as tables with constraints, stored procedures, functions, triggers, and views.


2. Database Structure
The database is named 'eduvos'. It includes the following tables:
- student: Stores student details such as student number, name, city, email, and phone.
- module: Contains module information including code, name, and credits.
- student_module: Associative table that tracks which students are enrolled in which modules.
- exam: Stores exam records (marks, date, entered_by, etc.) with constraints to ensure data integrity.
- module_stats: Aggregated statistics per module (attempts, distinctions, fails).
- exam_audit: Audit log for changes to exam marks and blocked insert attempts.
- top_performers: Stores details of students who achieved very high marks (>90).



3. Stored Procedures and Functions
The system includes several stored procedures and a function:
- sp_Populate_Module_Stats: Populates module_stats table with aggregated exam performance data.
- sp_Exam_Stats: Generates a summary report of total exams, passes, fails, and distinctions.
- sp_Insert_Exam_With_Validation: Safely inserts an exam record only if the student is enrolled; prevents invalid or duplicate entries.
- sp_Distinctions_Per_Module: Returns the count of distinctions (marks ≥ 80) per module.
- fn_Top_Student_Last30Days: Function that identifies the best-performing module in the last 30 days, based on average marks.


4. Triggers
The database uses triggers to enforce auditing and performance tracking:
- trg_exam_before_update: Logs old and new marks into exam_audit before any update.
- trg_exam_after_insert: Logs new exams into exam_audit and records top performers (mark > 90).


5. Views
The following views provide simplified access to data:
- vw_status: Shows student exam status (Pass, Fail, Distinction).
- vw_student_info: Provides updatable student basic info.
- vw_avg_marks_by_city: Summarises average marks grouped by city.


6. Example Usage
Example SQL queries and procedure calls:
- CALL sp_Exam_Stats();
- CALL sp_Populate_Module_Stats();
- CALL sp_Distinctions_Per_Module();
- SELECT fn_Top_Student_Last30Days();
- SELECT * FROM vw_status;
- SELECT * FROM vw_avg_marks_by_city;


7. Notes
- This script is designed for MySQL 8.0+.
- Ensure STRICT_ALL_TABLES mode is enabled for enforcing data integrity.
- Foreign keys enforce referential integrity across tables.
- The system demonstrates advanced SQL concepts: transactions, savepoints, isolation levels, auditing, and performance tracking.
   
