USE ProjectExecutionDB;
GO
SET XACT_ABORT ON;

;WITH i AS (SELECT InvoiceID, InvoiceDate, Amount, ROW_NUMBER() OVER (ORDER BY InvoiceID) AS rn
            FROM dbo.Invoices WHERE InvoiceID % 10 <> 9),
p AS (SELECT *, ROW_NUMBER() OVER (ORDER BY PaymentID) AS rn FROM dbo.Payments)
UPDATE p SET InvoiceID = i.InvoiceID,
    Amount = CASE WHEN i.InvoiceID % 10 = 8 THEN ROUND(i.Amount * 0.5, 2) ELSE i.Amount END,
    PaymentDate = CASE WHEN DATEADD(DAY, 3 + i.InvoiceID % 40, i.InvoiceDate) > '20261225' THEN '20261225'
                       ELSE DATEADD(DAY, 3 + i.InvoiceID % 40, i.InvoiceDate) END
FROM p JOIN i ON i.rn = p.rn;

UPDATE dbo.Payments SET ModifiedAt = PaymentDate;

EXEC dbo.usp_RecalculateInvoiceStatus @AsOfDate = '20261225';

UPDATE i SET ModifiedAt = ISNULL(p.d, i.InvoiceDate)
FROM dbo.Invoices i
LEFT JOIN (SELECT InvoiceID, MAX(PaymentDate) AS d FROM dbo.Payments GROUP BY InvoiceID) p
  ON p.InvoiceID = i.InvoiceID;
GO

ALTER TABLE dbo.Customers ADD CONSTRAINT UQ_Customers_Email UNIQUE (Email);
ALTER TABLE dbo.Employees ADD CONSTRAINT UQ_Employees_Email UNIQUE (Email);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT UQ_PA_ProjectEmployee UNIQUE (ProjectID, EmployeeID);
ALTER TABLE dbo.ProjectTasks ADD CONSTRAINT UQ_PT_ProjectNumber UNIQUE (ProjectID, TaskNumber);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT UQ_WR_AssignmentDate UNIQUE (AssignmentID, ReportDate);
GO

ALTER TABLE dbo.Customers WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.Employees WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.Projects WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.ProjectAssignments WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.ProjectTasks WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.WorkReports WITH CHECK CHECK CONSTRAINT ALL;
ALTER TABLE dbo.Payments WITH CHECK CHECK CONSTRAINT ALL;
GO

ENABLE TRIGGER dbo.trg_WorkReports_Validate ON dbo.WorkReports;
ENABLE TRIGGER dbo.trg_ProjectAssignments_Validate ON dbo.ProjectAssignments;
ENABLE TRIGGER dbo.trg_Projects_Validate ON dbo.Projects;
ENABLE TRIGGER dbo.trg_Payments_UpdateInvoiceStatus ON dbo.Payments;
ENABLE TRIGGER dbo.trg_Employees_PositionChange ON dbo.Employees;
GO

SELECT t.name, SUM(p.rows) AS rows_cnt
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY rows_cnt DESC;

SELECT name FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1
UNION ALL SELECT name FROM sys.check_constraints WHERE is_disabled = 1 OR is_not_trusted = 1
UNION ALL SELECT name FROM sys.triggers WHERE is_disabled = 1;

SELECT COUNT(*) AS ReportsOutsideAssignment
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
WHERE w.ReportDate < a.StartDate OR w.ReportDate > a.EndDate;

SELECT COUNT(*) AS ReportsWithoutHistory
FROM dbo.WorkReports w
LEFT JOIN dbo.vw_WorkReportDetails v ON v.ReportID = w.ReportID
WHERE v.ReportID IS NULL;

SELECT COUNT(*) AS ForeignTaskReports
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
JOIN dbo.ProjectTasks t ON t.TaskID = w.TaskID
WHERE a.ProjectID <> t.ProjectID;

SELECT a.EmployeeID, w.ReportDate
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
GROUP BY a.EmployeeID, w.ReportDate
HAVING SUM(w.HoursWorked) > 24;

SELECT h.EmployeeID
FROM (SELECT *, LEAD(DateFrom) OVER (PARTITION BY EmployeeID ORDER BY DateFrom) AS NextFrom,
             MIN(DateFrom) OVER (PARTITION BY EmployeeID) AS FirstFrom
      FROM dbo.EmployeePositionHistory) h
JOIN dbo.Employees e ON e.EmployeeID = h.EmployeeID
WHERE h.FirstFrom <> e.HireDate
   OR (h.NextFrom IS NOT NULL AND (h.DateTo IS NULL OR h.NextFrom <> DATEADD(DAY, 1, h.DateTo)))
   OR (h.NextFrom IS NULL AND ISNULL(h.DateTo, '99991231') <> ISNULL(e.TerminationDate, '99991231'));

SELECT a.AssignmentID
FROM dbo.ProjectAssignments a
JOIN dbo.Employees e ON e.EmployeeID = a.EmployeeID
WHERE a.StartDate < e.HireDate OR a.EndDate > e.TerminationDate;

SELECT w.ReportID
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
JOIN dbo.Employees e ON e.EmployeeID = a.EmployeeID
WHERE w.ReportDate < e.HireDate OR w.ReportDate > e.TerminationDate;

SELECT i.InvoiceID
FROM dbo.Invoices i
JOIN dbo.Payments p ON p.InvoiceID = i.InvoiceID
GROUP BY i.InvoiceID, i.Amount
HAVING SUM(p.Amount) > i.Amount;
GO