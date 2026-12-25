USE ProjectExecutionDB;
GO
SET STATISTICS IO, TIME ON;
GO
CHECKPOINT; DBCC DROPCLEANBUFFERS;
GO

SELECT v.EmployeeID, SUM(v.HoursWorked) AS Hrs, SUM(v.HoursWorked * v.BillingRate) AS Value
FROM dbo.vw_WorkReportDetails v
WHERE v.ProjectID = 100 AND v.ReportDate >= '20210101' AND v.ReportDate < '20270101'
GROUP BY v.EmployeeID;
GO
CHECKPOINT; DBCC DROPCLEANBUFFERS;
GO

SELECT YEAR(ReportDate) AS Y, MONTH(ReportDate) AS M,
       SUM(HoursWorked) AS Hrs,
       SUM(CASE WHEN IsBillable = 1 THEN HoursWorked ELSE 0 END) AS Billable
FROM dbo.WorkReports
WHERE ReportDate >= '20250101' AND ReportDate < '20250401'
GROUP BY YEAR(ReportDate), MONTH(ReportDate)
ORDER BY Y, M;
GO
CHECKPOINT; DBCC DROPCLEANBUFFERS;
GO

SELECT t.TaskID, t.TaskName, t.PlannedHours, ISNULL(SUM(w.HoursWorked), 0) AS FactHours
FROM dbo.ProjectTasks t
LEFT JOIN dbo.WorkReports w ON w.TaskID = t.TaskID
WHERE t.ProjectID = 100
GROUP BY t.TaskID, t.TaskName, t.PlannedHours;
GO
CHECKPOINT; DBCC DROPCLEANBUFFERS;
GO

SELECT TOP (20) c.CustomerID, c.CustomerName, SUM(i.Amount - ISNULL(p.Paid, 0)) AS Debt
FROM dbo.Invoices i
JOIN dbo.Projects pr ON pr.ProjectID = i.ProjectID
JOIN dbo.Customers c ON c.CustomerID = pr.CustomerID
OUTER APPLY (SELECT SUM(Amount) AS Paid FROM dbo.Payments WHERE InvoiceID = i.InvoiceID) p
WHERE i.DueDate < '20261225' AND i.Amount > ISNULL(p.Paid, 0)
GROUP BY c.CustomerID, c.CustomerName
ORDER BY Debt DESC;
GO
CHECKPOINT; DBCC DROPCLEANBUFFERS;
GO

SELECT a.ProjectID, COUNT(*) AS Reports, SUM(w.HoursWorked) AS Hrs
FROM dbo.ProjectAssignments a
JOIN dbo.WorkReports w ON w.AssignmentID = a.AssignmentID
WHERE a.EmployeeID = 10 AND w.ReportDate >= '20250101' AND w.ReportDate < '20260101'
GROUP BY a.ProjectID;
GO
SET STATISTICS IO, TIME OFF;
GO