USE ProjectExecutionDB;
GO

CREATE OR ALTER VIEW dbo.vw_WorkReportDetails
AS
SELECT w.ReportID,
    w.AssignmentID,
    a.ProjectID,
    a.EmployeeID,
    w.TaskID,
    t.TaskName,
    w.ReportDate,
    w.HoursWorked,
    w.TaskDescription,
    w.IsBillable,
    w.ModifiedAt,
    ph.PositionID,
    pos.SalaryHourlyRate AS SalaryRate,
    pos.BillingHourlyRate AS BillingRate
FROM dbo.WorkReports w
JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
JOIN dbo.ProjectTasks t ON t.TaskID = w.TaskID
JOIN dbo.EmployeePositionHistory ph
    ON ph.EmployeeID = a.EmployeeID
    AND w.ReportDate >= ph.DateFrom
    AND w.ReportDate <= ISNULL(ph.DateTo, '9999-12-31')
JOIN dbo.Positions pos ON pos.PositionID = ph.PositionID;
GO

CREATE OR ALTER FUNCTION dbo.fn_ProjectHours (@ProjectID int)
RETURNS decimal(12,2)
AS
BEGIN
    RETURN (
        SELECT ISNULL(SUM(w.HoursWorked), 0)
        FROM dbo.WorkReports w
        JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
        WHERE a.ProjectID = @ProjectID
    );
END
GO

CREATE OR ALTER FUNCTION dbo.fn_ProjectFinancials (@ProjectID int)
RETURNS TABLE
AS
RETURN
SELECT pr.ProjectID,
    pr.Budget,
    ISNULL(inv.Invoiced, 0) AS InvoicedAmount,
    ISNULL(pay.Paid, 0) AS PaidAmount,
    ISNULL(inv.Invoiced, 0) - ISNULL(pay.Paid, 0) AS DebtAmount
FROM dbo.Projects pr
OUTER APPLY (
    SELECT SUM(i.Amount) AS Invoiced
    FROM dbo.Invoices i
    WHERE i.ProjectID = pr.ProjectID
) inv
OUTER APPLY (
    SELECT SUM(p.Amount) AS Paid
    FROM dbo.Payments p
    JOIN dbo.Invoices i ON i.InvoiceID = p.InvoiceID
    WHERE i.ProjectID = pr.ProjectID
) pay
WHERE pr.ProjectID = @ProjectID;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AddWorkReport
    @AssignmentID int,
    @TaskID int,
    @ReportDate date,
    @HoursWorked decimal(4,2),
    @TaskDescription nvarchar(200) = NULL,
    @IsBillable bit = 1,
    @ReportID bigint OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT dbo.WorkReports (AssignmentID, TaskID, ReportDate, HoursWorked, TaskDescription, IsBillable)
        VALUES (@AssignmentID, @TaskID, @ReportDate, @HoursWorked, @TaskDescription, @IsBillable);
        SET @ReportID = SCOPE_IDENTITY();
    END TRY
    BEGIN CATCH
        SET @ReportID = NULL;
        THROW;
    END CATCH
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_GenerateMonthlyInvoices
    @Year int,
    @Month int,
    @PaymentTermDays int = 30
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @PeriodStart date = DATEFROMPARTS(@Year, @Month, 1);
    DECLARE @PeriodEnd date = EOMONTH(@PeriodStart);
    DECLARE @Prefix varchar(12) = 'INV-' + FORMAT(@Year, '0000') + FORMAT(@Month, '00') + '-';
    INSERT dbo.Invoices (InvoiceNumber, ProjectID, InvoiceDate, PeriodStart, PeriodEnd, DueDate, Amount, Status)
    SELECT @Prefix + RIGHT('000000' + CAST(d.ProjectID AS varchar(10)), 6),
        d.ProjectID,
        DATEADD(DAY, 3, @PeriodEnd),
        @PeriodStart,
        @PeriodEnd,
        DATEADD(DAY, 3 + @PaymentTermDays, @PeriodEnd),
        d.Amount,
        N'Issued'
    FROM (
        SELECT ProjectID, CONVERT(decimal(14,2), SUM(HoursWorked * BillingRate)) AS Amount
        FROM dbo.vw_WorkReportDetails
        WHERE IsBillable = 1 AND ReportDate >= @PeriodStart AND ReportDate <= @PeriodEnd
        GROUP BY ProjectID
    ) d
    WHERE d.Amount > 0
      AND NOT EXISTS (
          SELECT 1 FROM dbo.Invoices i
          WHERE i.ProjectID = d.ProjectID AND i.PeriodStart = @PeriodStart
      );
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_CalculatePayroll
    @Year int,
    @Month int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @PeriodStart date = DATEFROMPARTS(@Year, @Month, 1);
    DECLARE @PeriodEnd date = EOMONTH(@PeriodStart);
    INSERT dbo.Payroll (EmployeeID, PositionID, PayPeriod, HoursWorked, HourlyRate, Bonus, PaymentDate)
    SELECT h.EmployeeID,
        pos.PositionID,
        @PeriodStart,
        h.Hrs,
        pos.SalaryHourlyRate,
        CASE WHEN h.Hrs >= 100
             THEN CONVERT(decimal(12,2), ROUND(h.Hrs * pos.SalaryHourlyRate * 0.10, 2))
             ELSE CONVERT(decimal(12,2), 0) END,
        DATEADD(DAY, 9, @PeriodEnd)
    FROM (
        SELECT a.EmployeeID, CONVERT(decimal(8,2), SUM(w.HoursWorked)) AS Hrs
        FROM dbo.WorkReports w
        JOIN dbo.ProjectAssignments a ON a.AssignmentID = w.AssignmentID
        WHERE w.ReportDate >= @PeriodStart AND w.ReportDate <= @PeriodEnd
        GROUP BY a.EmployeeID
    ) h
    CROSS APPLY (
        SELECT TOP (1) x.PositionID
        FROM dbo.EmployeePositionHistory x
        WHERE x.EmployeeID = h.EmployeeID
          AND x.DateFrom <= @PeriodEnd
          AND ISNULL(x.DateTo, '9999-12-31') >= @PeriodStart
        ORDER BY x.DateFrom DESC
    ) ph
    JOIN dbo.Positions pos ON pos.PositionID = ph.PositionID
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.Payroll p
        WHERE p.EmployeeID = h.EmployeeID AND p.PayPeriod = @PeriodStart
    );
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecalculateInvoiceStatus
    @AsOfDate date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @AsOfDate = ISNULL(@AsOfDate, CAST(GETDATE() AS date));
    UPDATE inv
    SET Status = CASE
            WHEN ISNULL(p.Paid, 0) >= inv.Amount THEN N'Paid'
            WHEN ISNULL(p.Paid, 0) > 0 THEN N'PartiallyPaid'
            WHEN inv.DueDate < @AsOfDate THEN N'Overdue'
            ELSE N'Issued'
        END,
        ModifiedAt = SYSDATETIME()
    FROM dbo.Invoices inv
    LEFT JOIN (
        SELECT InvoiceID, SUM(Amount) AS Paid
        FROM dbo.Payments
        GROUP BY InvoiceID
    ) p ON p.InvoiceID = inv.InvoiceID;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_ProjectWorkReport
    @ProjectID int,
    @DateFrom date,
    @DateTo date
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.LastName + N' ' + e.FirstName AS Employee,
        pos.PositionName,
        COUNT(*) AS ReportsCount,
        SUM(v.HoursWorked) AS TotalHours,
        SUM(CASE WHEN v.IsBillable = 1 THEN v.HoursWorked ELSE 0 END) AS BillableHours,
        SUM(CASE WHEN v.IsBillable = 1 THEN v.HoursWorked * v.BillingRate ELSE 0 END) AS BilledValue
    FROM dbo.vw_WorkReportDetails v
    JOIN dbo.Employees e ON e.EmployeeID = v.EmployeeID
    JOIN dbo.Positions pos ON pos.PositionID = v.PositionID
    WHERE v.ProjectID = @ProjectID AND v.ReportDate BETWEEN @DateFrom AND @DateTo
    GROUP BY e.EmployeeID, e.LastName, e.FirstName, pos.PositionName
    ORDER BY TotalHours DESC;
END
GO