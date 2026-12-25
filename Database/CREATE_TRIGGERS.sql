USE ProjectExecutionDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_WorkReports_Validate
ON dbo.WorkReports
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.ProjectAssignments a ON a.AssignmentID = i.AssignmentID
        WHERE i.ReportDate < a.StartDate OR i.ReportDate > a.EndDate
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, N'Дата звіту виходить за межі періоду призначення виконавця на проект.', 1;
    END

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.ProjectAssignments a ON a.AssignmentID = i.AssignmentID
        JOIN dbo.ProjectTasks t ON t.TaskID = i.TaskID
        WHERE a.ProjectID <> t.ProjectID
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50005, N'Задача не належить проєкту призначення.', 1;
    END

    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DISTINCT a.EmployeeID, i.ReportDate
            FROM inserted i
            JOIN dbo.ProjectAssignments a ON a.AssignmentID = i.AssignmentID
        ) k
        JOIN dbo.ProjectAssignments a2 ON a2.EmployeeID = k.EmployeeID
        JOIN dbo.WorkReports w ON w.AssignmentID = a2.AssignmentID AND w.ReportDate = k.ReportDate
        GROUP BY k.EmployeeID, k.ReportDate
        HAVING SUM(w.HoursWorked) > 24
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, N'Сумарна кількість годин виконавця за добу перевищує 24.', 1;
    END
END
GO

CREATE OR ALTER TRIGGER dbo.trg_ProjectAssignments_Validate
ON dbo.ProjectAssignments
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.Projects p ON p.ProjectID = i.ProjectID
        JOIN dbo.Employees e ON e.EmployeeID = i.EmployeeID
        WHERE i.StartDate < p.StartDate
           OR i.EndDate > ISNULL(p.ActualEndDate, p.PlannedEndDate)
           OR i.StartDate < e.HireDate
           OR i.EndDate > e.TerminationDate
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50004, N'Призначення виходить за межі проекту або починається до прийому виконавця на роботу.', 1;
    END
END
GO

CREATE OR ALTER TRIGGER dbo.trg_Projects_Validate
ON dbo.Projects
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.ProjectStatuses s ON s.StatusID = i.StatusID
        WHERE s.StatusName = N'Completed' AND i.ActualEndDate IS NULL
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50010, N'Для завершеного проекту необхідно вказати фактичну дату завершення.', 1;
    END
END
GO

CREATE OR ALTER TRIGGER dbo.trg_Payments_UpdateInvoiceStatus
ON dbo.Payments
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ids TABLE (InvoiceID int PRIMARY KEY);
    INSERT @ids (InvoiceID)
    SELECT InvoiceID FROM inserted
    UNION
    SELECT InvoiceID FROM deleted;

    IF EXISTS (
        SELECT 1
        FROM dbo.Invoices inv
        JOIN @ids x ON x.InvoiceID = inv.InvoiceID
        WHERE (SELECT ISNULL(SUM(p.Amount), 0) FROM dbo.Payments p WHERE p.InvoiceID = inv.InvoiceID) > inv.Amount
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50003, N'Сума оплат перевищує суму рахунку.', 1;
    END

    UPDATE inv
    SET Status = CASE
            WHEN p.Paid >= inv.Amount THEN N'Paid'
            WHEN p.Paid > 0 THEN N'PartiallyPaid'
            WHEN inv.DueDate < CAST(GETDATE() AS date) THEN N'Overdue'
            ELSE N'Issued'
        END,
        ModifiedAt = SYSDATETIME()
    FROM dbo.Invoices inv
    JOIN @ids x ON x.InvoiceID = inv.InvoiceID
    OUTER APPLY (
        SELECT ISNULL(SUM(pp.Amount), 0) AS Paid
        FROM dbo.Payments pp
        WHERE pp.InvoiceID = inv.InvoiceID
    ) p;
END
GO

CREATE OR ALTER TRIGGER dbo.trg_Employees_PositionChange
ON dbo.Employees
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(PositionID) RETURN;

    DECLARE @Today date = CAST(GETDATE() AS date);

    UPDATE h
    SET DateTo = DATEADD(DAY, -1, @Today)
    FROM dbo.EmployeePositionHistory h
    JOIN inserted i ON i.EmployeeID = h.EmployeeID
    JOIN deleted d ON d.EmployeeID = i.EmployeeID
    WHERE h.DateTo IS NULL AND i.PositionID <> d.PositionID;

    INSERT dbo.EmployeePositionHistory (EmployeeID, PositionID, DepartmentID, DateFrom, DateTo)
    SELECT i.EmployeeID, i.PositionID, i.DepartmentID, @Today, NULL
    FROM inserted i
    JOIN deleted d ON d.EmployeeID = i.EmployeeID
    WHERE i.PositionID <> d.PositionID;
END
GO