USE ProjectExecutionDB;
GO

DISABLE TRIGGER dbo.trg_WorkReports_Validate ON dbo.WorkReports;
DISABLE TRIGGER dbo.trg_ProjectAssignments_Validate ON dbo.ProjectAssignments;
DISABLE TRIGGER dbo.trg_Projects_Validate ON dbo.Projects;
DISABLE TRIGGER dbo.trg_Payments_UpdateInvoiceStatus ON dbo.Payments;
DISABLE TRIGGER dbo.trg_Employees_PositionChange ON dbo.Employees;
GO

ALTER TABLE dbo.Customers NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.Employees NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.Projects NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.ProjectAssignments NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.ProjectTasks NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.WorkReports NOCHECK CONSTRAINT ALL;
ALTER TABLE dbo.Payments NOCHECK CONSTRAINT ALL;
GO

ALTER TABLE dbo.Customers DROP CONSTRAINT IF EXISTS UQ_Customers_Email;
ALTER TABLE dbo.Employees DROP CONSTRAINT IF EXISTS UQ_Employees_Email;
ALTER TABLE dbo.ProjectAssignments DROP CONSTRAINT IF EXISTS UQ_PA_ProjectEmployee;
ALTER TABLE dbo.ProjectTasks DROP CONSTRAINT IF EXISTS UQ_PT_ProjectNumber;
ALTER TABLE dbo.WorkReports DROP CONSTRAINT IF EXISTS UQ_WR_AssignmentDate;
GO