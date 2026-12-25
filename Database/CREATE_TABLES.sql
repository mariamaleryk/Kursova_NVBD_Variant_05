USE ProjectExecutionDB;
GO

CREATE TABLE dbo.Cities (
    CityID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Cities PRIMARY KEY,
    CityName nvarchar(60) NOT NULL,
    Region nvarchar(60) NOT NULL
);

CREATE TABLE dbo.Departments (
    DepartmentID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Departments PRIMARY KEY,
    DepartmentName nvarchar(80) NOT NULL
);

CREATE TABLE dbo.Positions (
    PositionID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Positions PRIMARY KEY,
    PositionName nvarchar(80) NOT NULL,
    SalaryHourlyRate decimal(10,2) NOT NULL,
    BillingHourlyRate decimal(10,2) NOT NULL
);

CREATE TABLE dbo.ProjectCategories (
    CategoryID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProjectCategories PRIMARY KEY,
    CategoryName nvarchar(80) NOT NULL,
    Description nvarchar(300) NULL
);

CREATE TABLE dbo.ProjectStatuses (
    StatusID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProjectStatuses PRIMARY KEY,
    StatusName nvarchar(40) NOT NULL
);

CREATE TABLE dbo.Customers (
    CustomerID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Customers PRIMARY KEY,
    CustomerName nvarchar(150) NOT NULL,
    CustomerType nvarchar(20) NOT NULL,
    Email nvarchar(120) NOT NULL,
    Phone nvarchar(20) NULL,
    CityID int NOT NULL,
    RegistrationDate date NOT NULL,
    IsActive bit NOT NULL
);

CREATE TABLE dbo.Employees (
    EmployeeID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Employees PRIMARY KEY,
    FirstName nvarchar(50) NOT NULL,
    LastName nvarchar(60) NOT NULL,
    Email nvarchar(120) NOT NULL,
    PositionID int NOT NULL,
    DepartmentID int NOT NULL,
    HireDate date NOT NULL,
    TerminationDate date NULL,
    IsActive bit NOT NULL
);

CREATE TABLE dbo.EmployeePositionHistory (
    HistoryID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_EmployeePositionHistory PRIMARY KEY,
    EmployeeID int NOT NULL,
    PositionID int NOT NULL,
    DepartmentID int NOT NULL,
    DateFrom date NOT NULL,
    DateTo date NULL
);

CREATE TABLE dbo.Projects (
    ProjectID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Projects PRIMARY KEY,
    ProjectName nvarchar(200) NOT NULL,
    CustomerID int NOT NULL,
    CategoryID int NOT NULL,
    StatusID int NOT NULL,
    ManagerID int NOT NULL,
    StartDate date NOT NULL,
    PlannedEndDate date NOT NULL,
    ActualEndDate date NULL,
    Budget decimal(14,2) NOT NULL,
    ModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE dbo.ProjectAssignments (
    AssignmentID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProjectAssignments PRIMARY KEY,
    ProjectID int NOT NULL,
    EmployeeID int NOT NULL,
    ProjectRole nvarchar(80) NOT NULL,
    StartDate date NOT NULL,
    EndDate date NOT NULL,
    AllocationPercent tinyint NOT NULL
);

CREATE TABLE dbo.ProjectTasks (
    TaskID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProjectTasks PRIMARY KEY,
    ProjectID int NOT NULL,
    TaskNumber int NOT NULL,
    TaskName nvarchar(200) NOT NULL,
    PlannedHours decimal(8,2) NOT NULL,
    ModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE dbo.WorkReports (
    ReportID bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_WorkReports PRIMARY KEY,
    AssignmentID int NOT NULL,
    TaskID int NOT NULL,
    ReportDate date NOT NULL,
    HoursWorked decimal(4,2) NOT NULL,
    TaskDescription nvarchar(200) NULL,
    IsBillable bit NOT NULL,
    ModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE dbo.Invoices (
    InvoiceID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Invoices PRIMARY KEY,
    InvoiceNumber varchar(20) NOT NULL,
    ProjectID int NOT NULL,
    InvoiceDate date NOT NULL,
    PeriodStart date NOT NULL,
    PeriodEnd date NOT NULL,
    DueDate date NOT NULL,
    Amount decimal(14,2) NOT NULL,
    Status nvarchar(20) NOT NULL,
    ModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE dbo.Payments (
    PaymentID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Payments PRIMARY KEY,
    InvoiceID int NOT NULL,
    PaymentDate date NOT NULL,
    Amount decimal(14,2) NOT NULL,
    PaymentMethod nvarchar(20) NOT NULL,
    ModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE dbo.Payroll (
    PayrollID int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Payroll PRIMARY KEY,
    EmployeeID int NOT NULL,
    PositionID int NOT NULL,
    PayPeriod date NOT NULL,
    HoursWorked decimal(8,2) NOT NULL,
    HourlyRate decimal(10,2) NOT NULL,
    Bonus decimal(12,2) NOT NULL,
    GrossAmount AS CONVERT(decimal(14,2), HoursWorked * HourlyRate + Bonus) PERSISTED,
    PaymentDate date NOT NULL
);
GO