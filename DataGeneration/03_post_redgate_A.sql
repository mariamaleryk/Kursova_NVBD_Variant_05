USE ProjectExecutionDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

DROP TABLE IF EXISTS #P, #Pick, #A;
DELETE dbo.Payroll;
DELETE dbo.Invoices;
DELETE dbo.EmployeePositionHistory;
GO

UPDATE dbo.Employees
SET Email = CONCAT('emp', EmployeeID, '@company.example'),
    HireDate = CASE WHEN EmployeeID % 5 = 0
        THEN DATEADD(DAY, (EmployeeID * 37) % 1826, CAST('20210101' AS date))
        ELSE DATEADD(DAY, EmployeeID % 1095, CAST('20180101' AS date)) END,
    TerminationDate = NULL,
    IsActive = 1;

UPDATE e
SET TerminationDate = DATEADD(DAY, (e.EmployeeID * 53) % (DATEDIFF(DAY, b.d, '20261130') + 1), b.d),
    IsActive = 0
FROM dbo.Employees e
CROSS APPLY (SELECT CASE WHEN DATEADD(DAY, 365, e.HireDate) > '20220101'
                         THEN DATEADD(DAY, 365, e.HireDate)
                         ELSE CAST('20220101' AS date) END AS d) b
WHERE e.EmployeeID % 8 = 3 AND b.d <= '20261130';
GO

;WITH p AS (SELECT PositionID, ROW_NUMBER() OVER (ORDER BY PositionID) AS n FROM dbo.Positions),
d AS (SELECT DepartmentID, ROW_NUMBER() OVER (ORDER BY DepartmentID) AS n FROM dbo.Departments),
c AS (SELECT * FROM (VALUES
    (0,1,2,3,1),(1,2,3,4,1),(2,3,4,5,1),(3,6,7,8,1),(4,7,8,9,1),(5,10,11,12,2),
    (6,13,14,15,3),(7,14,15,16,3),(8,17,18,42,4),(9,19,20,21,6),(10,20,22,23,6),
    (11,20,24,25,5),(12,26,27,28,7),(13,27,28,29,7),(14,28,30,31,8),(15,30,32,33,9),
    (16,32,33,42,10),(17,32,34,42,14),(18,35,36,37,11),(19,38,39,40,12),
    (20,39,40,41,13),(21,40,41,43,13),(22,2,3,4,15),(23,6,7,8,16),
    (24,1,2,3,18),(25,4,5,42,17)
) x(n, p1, p2, p3, dep)),
v AS (
    SELECT e.EmployeeID, e.TerminationDate, x.Step, x.DateFrom,
           CASE x.Step WHEN 0 THEN c.p1 WHEN 1 THEN c.p2 ELSE c.p3 END AS PosN,
           CASE WHEN x.Step = 2 AND e.EmployeeID % 7 = 0 THEN 17 ELSE c.dep END AS DepN
    FROM dbo.Employees e
    JOIN c ON c.n = e.EmployeeID % 26
    CROSS APPLY (SELECT DATEADD(DAY, 365 + (e.EmployeeID * 13) % 720,
        CASE WHEN e.HireDate > '20210101' THEN e.HireDate ELSE CAST('20210101' AS date) END) AS d1) a
    CROSS APPLY (VALUES
        (0, e.HireDate, 1),
        (1, a.d1, CASE WHEN e.EmployeeID % 3 <> 0 THEN 1 ELSE 0 END),
        (2, DATEADD(DAY, 540 + (e.EmployeeID * 7) % 540, a.d1),
            CASE WHEN e.EmployeeID % 3 <> 0 AND e.EmployeeID % 4 = 1 THEN 1 ELSE 0 END)
    ) x(Step, DateFrom, Keep)
    WHERE x.Keep = 1
      AND (x.Step = 0 OR (x.DateFrom <= '20261130'
           AND (e.TerminationDate IS NULL OR x.DateFrom <= DATEADD(DAY, -90, e.TerminationDate))))
)
INSERT dbo.EmployeePositionHistory (EmployeeID, PositionID, DepartmentID, DateFrom, DateTo)
SELECT v.EmployeeID, p.PositionID, d.DepartmentID, v.DateFrom,
       ISNULL(DATEADD(DAY, -1, LEAD(v.DateFrom) OVER (PARTITION BY v.EmployeeID ORDER BY v.DateFrom)),
              v.TerminationDate)
FROM v
JOIN p ON p.n = v.PosN
JOIN d ON d.n = v.DepN;

UPDATE e
SET PositionID = h.PositionID, DepartmentID = h.DepartmentID
FROM dbo.Employees e
CROSS APPLY (SELECT TOP (1) PositionID, DepartmentID
             FROM dbo.EmployeePositionHistory
             WHERE EmployeeID = e.EmployeeID ORDER BY DateFrom DESC) h;
GO

DECLARE @Cut date = '20261130';

UPDATE dbo.Projects
SET PlannedEndDate = DATEADD(DAY, 90 + (ProjectID * 37) % 450, StartDate);

UPDATE p SET
    ActualEndDate = CASE WHEN p.PlannedEndDate <= @Cut THEN
        CASE WHEN DATEADD(DAY, p.ProjectID % 46 - 15, p.PlannedEndDate) > @Cut THEN @Cut
             ELSE DATEADD(DAY, p.ProjectID % 46 - 15, p.PlannedEndDate) END END,
    StatusID = s.StatusID,
    ModifiedAt = CASE WHEN p.PlannedEndDate <= @Cut THEN p.PlannedEndDate ELSE @Cut END
FROM dbo.Projects p
JOIN dbo.ProjectStatuses s ON s.StatusName =
    CASE WHEN p.PlannedEndDate <= @Cut AND p.ProjectID % 25 = 0 THEN N'Cancelled'
         WHEN p.PlannedEndDate <= @Cut AND p.ProjectID % 10 = 0 THEN N'Maintenance'
         WHEN p.PlannedEndDate <= @Cut THEN N'Completed'
         WHEN p.ProjectID % 20 = 0 THEN N'OnHold'
         WHEN p.ProjectID % 7 = 0 THEN N'Testing & QA'
         ELSE N'InProgress' END;
GO

DROP TABLE IF EXISTS #P, #Pick;
DECLARE @P int = (SELECT COUNT(*) FROM dbo.Projects),
        @A int = (SELECT COUNT(*) FROM dbo.ProjectAssignments);
IF @A % @P <> 0 THROW 51000, N'Перевірте кількість рядків.', 1;
DECLARE @K int = @A / @P;

SELECT ProjectID, StartDate, ISNULL(ActualEndDate, PlannedEndDate) AS EndDate,
       ROW_NUMBER() OVER (ORDER BY ProjectID) - 1 AS n
INTO #P FROM dbo.Projects;

;WITH cand AS (
    SELECT p.n, e.EmployeeID, s.S, f.F,
           ROW_NUMBER() OVER (PARTITION BY p.n
               ORDER BY HASHBYTES('MD5', CONCAT(p.ProjectID, '-', e.EmployeeID))) - 1 AS slot
    FROM #P p
    CROSS JOIN dbo.Employees e
    CROSS APPLY (SELECT DATEADD(DAY, (e.EmployeeID + p.ProjectID) % 15, p.StartDate) AS d) o
    CROSS APPLY (SELECT CASE WHEN e.HireDate > o.d THEN e.HireDate ELSE o.d END AS S) s
    CROSS APPLY (SELECT CASE WHEN e.TerminationDate < p.EndDate
                             THEN e.TerminationDate ELSE p.EndDate END AS F) f
    WHERE DATEDIFF(DAY, s.S, CASE WHEN f.F > '20261130' THEN '20261130' ELSE f.F END) >= 29
)
SELECT n, slot, EmployeeID, S, F INTO #Pick FROM cand WHERE slot < @K;

IF (SELECT COUNT(*) FROM #Pick) <> @A THROW 51003, N'Бракує доступних виконавців.', 1;

;WITH a AS (SELECT *, ROW_NUMBER() OVER (ORDER BY AssignmentID) - 1 AS rn FROM dbo.ProjectAssignments)
UPDATE a SET ProjectID = p.ProjectID, EmployeeID = k.EmployeeID, StartDate = k.S, EndDate = k.F
FROM a
JOIN #P p ON p.n = a.rn % @P
JOIN #Pick k ON k.n = p.n AND k.slot = a.rn / @P;

UPDATE pr SET ManagerID = m.EmployeeID
FROM dbo.Projects pr
CROSS APPLY (
    SELECT TOP (1) e.EmployeeID FROM dbo.Employees e
    WHERE e.HireDate <= pr.StartDate
      AND (e.TerminationDate IS NULL
           OR e.TerminationDate >= ISNULL(pr.ActualEndDate, pr.PlannedEndDate))
    ORDER BY HASHBYTES('MD5', CONCAT('m', pr.ProjectID, '-', e.EmployeeID))
) m;

DROP TABLE #P, #Pick;
GO

UPDATE dbo.Customers SET Email = CONCAT('client', CustomerID, '@mail.example');

UPDATE c SET RegistrationDate = DATEADD(DAY, -30, m.d)
FROM dbo.Customers c
JOIN (SELECT CustomerID, MIN(StartDate) AS d FROM dbo.Projects GROUP BY CustomerID) m
  ON m.CustomerID = c.CustomerID
WHERE c.RegistrationDate > DATEADD(DAY, -30, m.d);
GO

DECLARE @A int = (SELECT COUNT(*) FROM dbo.ProjectAssignments),
        @W int = (SELECT COUNT(*) FROM dbo.WorkReports);
DECLARE @Per int = (@W + @A - 1) / @A;

SELECT AssignmentID, StartDate,
       DATEDIFF(DAY, StartDate, CASE WHEN EndDate > '20261130' THEN '20261130' ELSE EndDate END) + 1 AS Len,
       ROW_NUMBER() OVER (ORDER BY AssignmentID) - 1 AS n
INTO #A FROM dbo.ProjectAssignments;
CREATE UNIQUE CLUSTERED INDEX IX_A ON #A(n);
IF EXISTS (SELECT 1 FROM #A WHERE Len < @Per) THROW 51001, N'Замало днів у призначенні.', 1;

;WITH w AS (SELECT AssignmentID, ReportDate, ModifiedAt,
                   ROW_NUMBER() OVER (ORDER BY ReportID) - 1 AS rn FROM dbo.WorkReports)
UPDATE w SET AssignmentID = a.AssignmentID,
    ReportDate = DATEADD(DAY, CAST((w.rn / @A) * a.Len / @Per AS int), a.StartDate),
    ModifiedAt = DATEADD(DAY, CAST((w.rn / @A) * a.Len / @Per AS int) + 1, CAST(a.StartDate AS datetime2(0)))
FROM w JOIN #A a ON a.n = w.rn % @A;

DROP TABLE #A;
GO

DECLARE @P int = (SELECT COUNT(*) FROM dbo.Projects);
IF (SELECT COUNT(*) FROM dbo.ProjectTasks) <> @P * 20
    THROW 51002, N'ProjectTasks має містити 20 рядків на проєкт.', 1;

;WITH t AS (SELECT ProjectID, TaskNumber, ModifiedAt,
                   ROW_NUMBER() OVER (ORDER BY TaskID) - 1 AS rn FROM dbo.ProjectTasks),
p AS (SELECT ProjectID, StartDate,
             ROW_NUMBER() OVER (ORDER BY ProjectID) - 1 AS n FROM dbo.Projects)
UPDATE t SET ProjectID = p.ProjectID,
    TaskNumber = t.rn / @P + 1,
    ModifiedAt = p.StartDate
FROM t JOIN p ON p.n = t.rn % @P;
GO

;WITH r AS (
    SELECT w.ReportID, a.ProjectID,
           ROW_NUMBER() OVER (PARTITION BY a.ProjectID ORDER BY w.ReportDate, w.ReportID) - 1 AS rn,
           COUNT(*) OVER (PARTITION BY a.ProjectID) AS cnt
    FROM dbo.WorkReports w
    JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
)
UPDATE w
SET w.TaskID = t.TaskID
FROM dbo.WorkReports w
JOIN r ON r.ReportID = w.ReportID
JOIN dbo.ProjectTasks t
  ON t.ProjectID = r.ProjectID
 AND t.TaskNumber = CAST((r.rn * 20) / r.cnt AS int) + 1;
GO

;WITH d AS (
    SELECT a.EmployeeID, w.ReportDate, SUM(w.HoursWorked) AS s
    FROM dbo.WorkReports w
    JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
    GROUP BY a.EmployeeID, w.ReportDate
    HAVING SUM(w.HoursWorked) > 12
)
UPDATE w
SET HoursWorked = CASE
        WHEN FLOOR(w.HoursWorked * 48 / d.s) / 4 < 0.25 THEN 0.25
        ELSE FLOOR(w.HoursWorked * 48 / d.s) / 4
    END
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
JOIN d ON d.EmployeeID = a.EmployeeID AND d.ReportDate = w.ReportDate;
GO

DECLARE @m date = '20210101', @y int, @mm int;
WHILE @m <= '20261101'
BEGIN
    SELECT @y = YEAR(@m), @mm = MONTH(@m);
    EXEC dbo.usp_GenerateMonthlyInvoices @Year = @y, @Month = @mm;
    EXEC dbo.usp_CalculatePayroll @Year = @y, @Month = @mm;
    SET @m = DATEADD(MONTH, 1, @m);
END

UPDATE dbo.Invoices SET ModifiedAt = InvoiceDate;

UPDATE p
SET Budget = ROUND(i.s * CASE WHEN p.ActualEndDate IS NULL
        THEN 1.2 + (p.ProjectID % 40) / 100.0 ELSE 0.9 + (p.ProjectID % 30) / 100.0 END, -2)
FROM dbo.Projects p
JOIN (SELECT ProjectID, SUM(Amount) AS s FROM dbo.Invoices GROUP BY ProjectID) i
  ON i.ProjectID = p.ProjectID;
GO

SELECT COUNT(*) AS PaymentsRows FROM dbo.Invoices WHERE InvoiceID % 10 <> 9;
GO