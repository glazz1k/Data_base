USE [Main]

-- Задание 1

CREATE ROLE Role_Manager
CREATE ROLE Role_Employee

GRANT SELECT, INSERT, UPDATE, DELETE ON Book TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Author TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Book_Author TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Book_Genre TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Edition TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Genre TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Publisher TO Role_Manager
GRANT SELECT, INSERT, UPDATE, DELETE ON Sale TO Role_Manager
GRANT SELECT ON Author TO Role_Manager WITH GRANT OPTION
GRANT EXECUTE ON SCHEMA::dbo TO Role_Manager

DENY SELECT, INSERT, UPDATE, DELETE ON Author TO Role_Employee
DENY SELECT, INSERT, UPDATE, DELETE ON Book_Author TO Role_Employee
DENY SELECT, INSERT, UPDATE, DELETE ON Book_Genre TO Role_Employee
DENY SELECT, INSERT, UPDATE, DELETE ON Genre TO Role_Employee
DENY SELECT, INSERT, UPDATE, DELETE ON Publisher TO Role_Employee
GRANT SELECT ON Book TO Role_Employee
GRANT SELECT, INSERT, UPDATE, DELETE ON Edition TO Role_Employee
GRANT SELECT, INSERT, UPDATE, DELETE ON Sale TO Role_Employee
GRANT EXECUTE ON dbo.sp_LossEdition TO Role_Employee


CREATE LOGIN User_koregin WITH PASSWORD = '1234567'
CREATE LOGIN User1_koregin WITH PASSWORD = '1234567'

CREATE USER User_koregin FOR LOGIN User_koregin
CREATE USER User1_koregin FOR LOGIN User1_koregin

ALTER ROLE Role_Manager ADD MEMBER User_koregin
ALTER ROLE Role_Employee ADD MEMBER User1_koregin

REVOKE SELECT ON Author TO Role_Employee

EXECUTE AS USER = 'User_koregin'
	SELECT id, full_name FROM Author
	SELECT code, title FROM Book
	EXEC dbo.sp_BookByGenre @genre = N'Фантастика'
	EXEC dbo.sp_LossEdition
	DELETE FROM Sale WHERE id = -1
	DELETE FROM Book WHERE code = 'B0'

	GRANT SELECT ON Author TO Role_Employee AS Role_Manager
	REVOKE SELECT ON Author TO Role_Employee AS Role_Manager
REVERT

EXECUTE AS USER = 'User1_koregin'
	SELECT id, full_name FROM Author
	SELECT code, title FROM Book
	EXEC dbo.sp_BookByGenre @genre = N'Фантастика'
	EXEC dbo.sp_LossEdition
	DELETE FROM Sale WHERE id = -1
	DELETE FROM Book WHERE code = 'B0'
REVERT

SELECT 
    OBJECT_NAME(major_id) AS object_name,
    permission_name,
    state_desc
FROM sys.database_permissions 
WHERE grantee_principal_id = DATABASE_PRINCIPAL_ID('Role_Manager')
	AND major_id > 0

SELECT 
    OBJECT_NAME(major_id) AS object_name,
    permission_name,
    state_desc
FROM sys.database_permissions 
WHERE grantee_principal_id = DATABASE_PRINCIPAL_ID('Role_Employee')
	AND major_id > 0


-- Задание 2

ALTER TABLE Book ALTER COLUMN title ADD MASKED WITH (FUNCTION = 'partial(3, "***", 0)')
ALTER TABLE Sale ALTER COLUMN discount ADD MASKED WITH (FUNCTION = 'default()')
ALTER TABLE Edition ALTER COLUMN purchase_price ADD MASKED WITH (FUNCTION = 'random(1, 999)')
GRANT UNMASK TO Role_Manager

GO
CREATE OR ALTER FUNCTION dbo.fn_MaskedData(@date DATE)
RETURNS NVARCHAR(50)
AS
BEGIN
	RETURN CAST(YEAR(@date) AS NVARCHAR(4)) + N' год'
END

GO
CREATE OR ALTER VIEW dbo.vw_MaskedSales
AS
SELECT
	id, 
	[date] = CASE
		WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
			THEN CAST([date] AS NVARCHAR(20))
			ELSE dbo.fn_MaskedData([date])
		END,
	[count],
	price = CASE
		WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
			THEN CAST(price AS NVARCHAR(20))
			ELSE '***'
		END,
	discount = CASE
		WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
			THEN CAST(discount AS NVARCHAR(10))
			ELSE '0%'
		END
FROM Sale
GO

CREATE OR ALTER PROCEDURE dbo.sp_MaskedBook
AS
BEGIN
	SET NOCOUNT ON;

	SELECT code,
		title = CASE 
            WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
                THEN title
                ELSE LEFT(title, 3) + '***'
            END,
		year_published = CASE 
            WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
                THEN CAST(year_published AS NVARCHAR(4))
                ELSE LEFT(CAST(year_published AS NVARCHAR(4)), 2) + '**'
            END,
		[language] = CASE 
            WHEN IS_MEMBER(N'Role_Manager') = 1 OR IS_MEMBER(N'db_owner') = 1
                THEN [language]
                ELSE '***' + RIGHT([language], 2)
            END
	FROM Book
END
GO

REVOKE SELECT ON Sale FROM Role_Employee
REVOKE SELECT ON Book FROM Role_Employee

GRANT SELECT ON dbo.vw_MaskedSales TO Role_Employee
GRANT EXECUTE ON dbo.sp_MaskedBook TO Role_Employee
GRANT SELECT ON dbo.vw_MaskedSales TO Role_Manager
GRANT EXECUTE ON dbo.sp_MaskedBook TO Role_Manager

ALTER TABLE Book ALTER COLUMN title DROP MASKED
ALTER TABLE Sale ALTER COLUMN discount DROP MASKED
ALTER TABLE Edition ALTER COLUMN purchase_price DROP MASKED

EXECUTE AS USER = 'User_koregin'
	SELECT * FROM Book
	SELECT * FROM Sale
	SELECT * FROM Edition

	SELECT * FROM vw_MaskedSales
	EXEC sp_MaskedBook
REVERT

EXECUTE AS USER = 'User1_koregin'
	SELECT * FROM Book
	SELECT * FROM Sale
	SELECT * FROM Edition

	SELECT * FROM vw_MaskedSales
	EXEC sp_MaskedBook
REVERT
