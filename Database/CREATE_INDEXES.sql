USE ProjectExecutionDB;
GO
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON; SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NUMERIC_ROUNDABORT OFF;
GO

CREATE INDEX IX_WR_Assignment_Date ON dbo.WorkReports (AssignmentID, ReportDate) INCLUDE (TaskID, HoursWorked, IsBillable);
CREATE INDEX IX_WR_ReportDate ON dbo.WorkReports (ReportDate) INCLUDE (AssignmentID, HoursWorked, IsBillable);
CREATE INDEX IX_WR_TaskID ON dbo.WorkReports (TaskID) INCLUDE (HoursWorked, ReportDate);

CREATE INDEX IX_PA_Employee ON dbo.ProjectAssignments (EmployeeID) INCLUDE (ProjectID, StartDate, EndDate);
CREATE INDEX IX_Projects_Customer ON dbo.Projects (CustomerID) INCLUDE (ProjectName, StatusID);
CREATE INDEX IX_Projects_Status ON dbo.Projects (StatusID);
CREATE INDEX IX_Projects_Manager ON dbo.Projects (ManagerID);
CREATE INDEX IX_Payments_Invoice ON dbo.Payments (InvoiceID) INCLUDE (Amount, PaymentDate);

CREATE INDEX IX_Invoices_Due ON dbo.Invoices (DueDate) INCLUDE (ProjectID, Amount, Status);
CREATE INDEX IX_Payroll_Period ON dbo.Payroll (PayPeriod) INCLUDE (EmployeeID, HoursWorked, GrossAmount);

CREATE INDEX IX_WR_ModifiedAt ON dbo.WorkReports (ModifiedAt);
CREATE INDEX IX_Invoices_ModifiedAt ON dbo.Invoices (ModifiedAt);
CREATE INDEX IX_Payments_ModifiedAt ON dbo.Payments (ModifiedAt);
GO