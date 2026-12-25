USE ProjectExecutionDB;
GO

ALTER TABLE dbo.Customers ADD CONSTRAINT FK_Customers_Cities FOREIGN KEY (CityID) REFERENCES dbo.Cities(CityID);

ALTER TABLE dbo.Employees ADD CONSTRAINT FK_Employees_Positions FOREIGN KEY (PositionID) REFERENCES dbo.Positions(PositionID);
ALTER TABLE dbo.Employees ADD CONSTRAINT FK_Employees_Departments FOREIGN KEY (DepartmentID) REFERENCES dbo.Departments(DepartmentID);

ALTER TABLE dbo.EmployeePositionHistory ADD CONSTRAINT FK_EPH_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);
ALTER TABLE dbo.EmployeePositionHistory ADD CONSTRAINT FK_EPH_Positions FOREIGN KEY (PositionID) REFERENCES dbo.Positions(PositionID);
ALTER TABLE dbo.EmployeePositionHistory ADD CONSTRAINT FK_EPH_Departments FOREIGN KEY (DepartmentID) REFERENCES dbo.Departments(DepartmentID);

ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Customers FOREIGN KEY (CustomerID) REFERENCES dbo.Customers(CustomerID);
ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Categories FOREIGN KEY (CategoryID) REFERENCES dbo.ProjectCategories(CategoryID);
ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Statuses FOREIGN KEY (StatusID) REFERENCES dbo.ProjectStatuses(StatusID);
ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Manager FOREIGN KEY (ManagerID) REFERENCES dbo.Employees(EmployeeID);

ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT FK_PA_Projects FOREIGN KEY (ProjectID) REFERENCES dbo.Projects(ProjectID);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT FK_PA_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);

ALTER TABLE dbo.WorkReports ADD CONSTRAINT FK_WR_Assignments FOREIGN KEY (AssignmentID) REFERENCES dbo.ProjectAssignments(AssignmentID);

ALTER TABLE dbo.Invoices ADD CONSTRAINT FK_Invoices_Projects FOREIGN KEY (ProjectID) REFERENCES dbo.Projects(ProjectID);
ALTER TABLE dbo.Payments ADD CONSTRAINT FK_Payments_Invoices FOREIGN KEY (InvoiceID) REFERENCES dbo.Invoices(InvoiceID);

ALTER TABLE dbo.Payroll ADD CONSTRAINT FK_Payroll_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);
ALTER TABLE dbo.Payroll ADD CONSTRAINT FK_Payroll_Positions FOREIGN KEY (PositionID) REFERENCES dbo.Positions(PositionID);

ALTER TABLE dbo.Cities ADD CONSTRAINT UQ_Cities_NameRegion UNIQUE (CityName, Region);
ALTER TABLE dbo.Departments ADD CONSTRAINT UQ_Departments_Name UNIQUE (DepartmentName);
ALTER TABLE dbo.Positions ADD CONSTRAINT UQ_Positions_Name UNIQUE (PositionName);
ALTER TABLE dbo.ProjectCategories ADD CONSTRAINT UQ_Categories_Name UNIQUE (CategoryName);
ALTER TABLE dbo.ProjectStatuses ADD CONSTRAINT UQ_Statuses_Name UNIQUE (StatusName);
ALTER TABLE dbo.Customers ADD CONSTRAINT UQ_Customers_Email UNIQUE (Email);
ALTER TABLE dbo.Employees ADD CONSTRAINT UQ_Employees_Email UNIQUE (Email);
ALTER TABLE dbo.EmployeePositionHistory ADD CONSTRAINT UQ_EPH_EmployeeFrom UNIQUE (EmployeeID, DateFrom);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT UQ_PA_ProjectEmployee UNIQUE (ProjectID, EmployeeID);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT UQ_WR_AssignmentDate UNIQUE (AssignmentID, ReportDate);
ALTER TABLE dbo.Invoices ADD CONSTRAINT UQ_Invoices_Number UNIQUE (InvoiceNumber);
ALTER TABLE dbo.Invoices ADD CONSTRAINT UQ_Invoices_ProjectPeriod UNIQUE (ProjectID, PeriodStart);
ALTER TABLE dbo.Payroll ADD CONSTRAINT UQ_Payroll_EmployeePeriod UNIQUE (EmployeeID, PayPeriod);

ALTER TABLE dbo.Positions ADD CONSTRAINT CK_Positions_Rates CHECK (SalaryHourlyRate > 0 AND BillingHourlyRate >= SalaryHourlyRate);

ALTER TABLE dbo.Customers ADD CONSTRAINT CK_Customers_Type CHECK (CustomerType IN (N'Company', N'Individual'));
ALTER TABLE dbo.Customers ADD CONSTRAINT CK_Customers_Email CHECK (Email LIKE N'%_@_%._%');

ALTER TABLE dbo.Employees ADD CONSTRAINT CK_Employees_Email CHECK (Email LIKE N'%_@_%._%');
ALTER TABLE dbo.Employees ADD CONSTRAINT CK_Employees_Termination CHECK (TerminationDate IS NULL OR TerminationDate >= HireDate);

ALTER TABLE dbo.EmployeePositionHistory ADD CONSTRAINT CK_EPH_Dates CHECK (DateTo IS NULL OR DateTo >= DateFrom);

ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_PlannedDates CHECK (PlannedEndDate >= StartDate);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_ActualDate CHECK (ActualEndDate IS NULL OR ActualEndDate >= StartDate);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Budget CHECK (Budget >= 0);

ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT CK_PA_Dates CHECK (EndDate >= StartDate);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT CK_PA_Allocation CHECK (AllocationPercent BETWEEN 1 AND 100);

ALTER TABLE dbo.WorkReports ADD CONSTRAINT CK_WR_Hours CHECK (HoursWorked >= 0 AND HoursWorked <= 24);

ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Amount CHECK (Amount >= 0);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Period CHECK (PeriodEnd >= PeriodStart);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Due CHECK (DueDate >= InvoiceDate);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Status CHECK (Status IN (N'Issued', N'PartiallyPaid', N'Paid', N'Overdue'));

ALTER TABLE dbo.Payments ADD CONSTRAINT CK_Payments_Amount CHECK (Amount > 0);
ALTER TABLE dbo.Payments ADD CONSTRAINT CK_Payments_Method CHECK (PaymentMethod IN (N'BankTransfer', N'Card', N'Cash'));

ALTER TABLE dbo.Payroll ADD CONSTRAINT CK_Payroll_Hours CHECK (HoursWorked >= 0);
ALTER TABLE dbo.Payroll ADD CONSTRAINT CK_Payroll_Bonus CHECK (Bonus >= 0);
ALTER TABLE dbo.Payroll ADD CONSTRAINT CK_Payroll_Period CHECK (DAY(PayPeriod) = 1);

ALTER TABLE dbo.Customers ADD CONSTRAINT DF_Customers_IsActive DEFAULT (1) FOR IsActive;
ALTER TABLE dbo.Customers ADD CONSTRAINT DF_Customers_RegDate DEFAULT (CAST(GETDATE() AS date)) FOR RegistrationDate;
ALTER TABLE dbo.Employees ADD CONSTRAINT DF_Employees_IsActive DEFAULT (1) FOR IsActive;
ALTER TABLE dbo.Projects ADD CONSTRAINT DF_Projects_ModifiedAt DEFAULT (SYSDATETIME()) FOR ModifiedAt;
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT DF_PA_Allocation DEFAULT (100) FOR AllocationPercent;
ALTER TABLE dbo.WorkReports ADD CONSTRAINT DF_WR_IsBillable DEFAULT (1) FOR IsBillable;
ALTER TABLE dbo.WorkReports ADD CONSTRAINT DF_WR_ModifiedAt DEFAULT (SYSDATETIME()) FOR ModifiedAt;
ALTER TABLE dbo.Invoices ADD CONSTRAINT DF_Invoices_Status DEFAULT (N'Issued') FOR Status;
ALTER TABLE dbo.Invoices ADD CONSTRAINT DF_Invoices_ModifiedAt DEFAULT (SYSDATETIME()) FOR ModifiedAt;
ALTER TABLE dbo.Payments ADD CONSTRAINT DF_Payments_ModifiedAt DEFAULT (SYSDATETIME()) FOR ModifiedAt;
ALTER TABLE dbo.Payroll ADD CONSTRAINT DF_Payroll_Bonus DEFAULT (0) FOR Bonus;

ALTER TABLE dbo.ProjectTasks ADD CONSTRAINT FK_PT_Projects FOREIGN KEY (ProjectID) REFERENCES dbo.Projects(ProjectID);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT FK_WR_Tasks FOREIGN KEY (TaskID) REFERENCES dbo.ProjectTasks(TaskID);
ALTER TABLE dbo.ProjectTasks ADD CONSTRAINT UQ_PT_ProjectNumber UNIQUE (ProjectID, TaskNumber);
ALTER TABLE dbo.ProjectTasks ADD CONSTRAINT CK_PT_Hours CHECK (PlannedHours > 0);
ALTER TABLE dbo.ProjectTasks ADD CONSTRAINT DF_PT_ModifiedAt DEFAULT (SYSDATETIME()) FOR ModifiedAt;
GO