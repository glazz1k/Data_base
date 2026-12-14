USE [Main]

--Процедуры

--a) Процедура без параметров, выдающая список убыточных тиражей по всем книгам 
--(тираж убыточный, если он поступил более месяца назад и затраты на него превышают выручку от продажи на текущий день)
GO

CREATE OR ALTER PROCEDURE dbo.sp_LossEdition
AS
BEGIN
	SET NOCOUNT ON;

	WITH Revenue AS (
		SELECT e.id,
			e.arrival_date,
			e.purchase_price,
			e.[count] AS edition_count,
			e.book_code,
			e.purchase_price * e.[count] AS total_cost,
			CAST(ISNULL(SUM(s.price * s.[count] * (1 - s.discount / 100.0)), 0) AS DECIMAL(10,2)) AS revenue
		FROM Edition e
			LEFT JOIN Sale s ON s.edition_id = e.id
		GROUP BY e.id, e.arrival_date, e.purchase_price, e.[count], e.book_code
	)

	SELECT r.id AS edition_id,
		b.code AS book_code,
		b.title AS book_title,
		r.arrival_date,
		r.purchase_price,
		r.edition_count,
		r.total_cost,
		r.revenue,
		CAST(r.revenue - r.total_cost AS DECIMAL(10,2)) AS profit
	FROM Revenue r
		JOIN Book b ON r.book_code = b.code
	WHERE r.arrival_date < DATEADD(MONTH, -1, (SELECT MAX([date]) FROM Sale))
		AND r.revenue < r.total_cost
	ORDER BY profit
END

EXEC dbo.sp_LossEdition


--b) Процедура, на входе получающая название темы и формирующая список книг по этой теме
GO

CREATE OR ALTER PROCEDURE dbo.sp_BookByGenre
	@genre NVARCHAR(50)
AS
BEGIN
	SET NOCOUNT ON;

	SELECT b.code,
		b.title,
		b.year_published,
		g.[name] AS genre_name
	FROM Book b
		JOIN Book_Genre bg ON bg.book_code = b.code
		JOIN Genre g ON g.id = bg.genre_id
	WHERE g.[name] = @genre
END

EXEC dbo.sp_BookByGenre @genre = N'Фантастика'

--c) Процедура, на входе получающая имя автора, выходной параметр - 
--название наиболее популярной книги этого автора (если таких несколько, выдать любое)
GO

CREATE OR ALTER PROCEDURE dbo.TheBestBook
	@author_name NVARCHAR(200),
	@book_name NVARCHAR(100) OUTPUT
AS
BEGIN
	SET NOCOUNT ON;

	SELECT TOP 1 @book_name = b.title
	FROM Book b
		JOIN Book_Author ba ON b.code = ba.book_code
		JOIN Author a ON a.id = ba.author_id
		LEFT JOIN Edition e ON e.book_code = b.code
		LEFT JOIN Sale s ON s.edition_id = e.id
	WHERE a.full_name = @author_name
	GROUP BY b.code, b.title
	ORDER BY ISNULL(SUM(s.[count]), 0) DESC, b.title
END

DECLARE @top_book NVARCHAR(100)

EXEC dbo.TheBestBook
	@author_name = N'Антон Чехов',
	@book_name = @top_book OUTPUT

SELECT @top_book AS TheBestBook

--d) Процедура, вызывающая вложенную процедуру, выдающую на выходе 
--количество убыточных тиражей, и вычисляющая процент убыточных тиражей
GO

CREATE OR ALTER PROCEDURE dbo.sp_CountLossEditions
	@loss_count INT OUTPUT
AS
BEGIN
	SET NOCOUNT ON;

	WITH Revenue AS (
		SELECT e.id,
			e.arrival_date,
			e.purchase_price,
			e.[count] AS edition_count,
			e.purchase_price * e.[count] AS total_cost,
			CAST(ISNULL(SUM(s.price * s.[count] * (1 - s.discount / 100.0)), 0) AS DECIMAL(10,2)) AS revenue
		FROM Edition e
			LEFT JOIN Sale s ON s.edition_id = e.id
		GROUP BY e.id, e.arrival_date, e.purchase_price, e.[count]
	)

	SELECT @loss_count = COUNT(*)
	FROM Revenue
	WHERE arrival_date < DATEADD(MONTH, -1, (SELECT MAX([date]) FROM Sale))
		AND revenue < total_cost
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_LossEditionsPercent
	@loss_percent DECIMAL(5,2) OUTPUT
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @loss_cnt INT, @total_count INT
	EXEC dbo.sp_CountLossEditions @loss_count = @loss_cnt OUTPUT

	SELECT @total_count = COUNT(*) FROM Edition

	IF @total_count = 0
		SET @loss_percent = 0.0
	ELSE
		SET @loss_percent = CAST(@loss_cnt AS DECIMAL(5,2)) * 100.0 / @total_count
END

DECLARE @lossPcnt DECIMAL(5,2)

EXEC dbo.sp_LossEditionsPercent 
	@loss_percent = @lossPcnt OUTPUT

SELECT @lossPcnt AS LossPercent

--Функции

--a) Скалярная функция, выдающая название самой продаваемой книги (наибольшее количество проданных экземпляров по всем тиражам)
GO

CREATE OR ALTER FUNCTION dbo.fn_TopSellingBook()
RETURNS NVARCHAR(100)
AS
BEGIN
	DECLARE @title NVARCHAR(100)

	SELECT TOP 1 @title = b.title
	FROM Book b
		LEFT JOIN Edition e ON e.book_code = b.code
		LEFT JOIN Sale s ON s.edition_id = e.id
	GROUP BY b.code, b.title
	ORDER BY ISNULL(SUM(s.[count]), 0) DESC

	RETURN @title
END
GO

SELECT dbo.fn_TopSellingBook() AS TopSellingBook

--b) Inline-функция, возвращающая список книг, все тиражи которых распроданы
GO

CREATE OR ALTER FUNCTION dbo.fn_SoldBooks()
RETURNS TABLE
AS
RETURN (
	SELECT b.code,
		b.title
	FROM Book b
	WHERE EXISTS (SELECT 1 FROM Edition e WHERE e.book_code = b.code)
		AND NOT EXISTS (
			SELECT 1
			FROM Edition e
			WHERE e.book_code = b.code
				AND ISNULL(
					(SELECT SUM(s.[count])
					FROM Sale s 
					WHERE s.edition_id = e.id), 0) < e.[count]
		)
)
GO

SELECT * FROM dbo.fn_SoldBooks()

--c) Multi-statement-функция, выдающая список наиболее популярных авторов
GO

CREATE OR ALTER FUNCTION dbo.fn_PopularAuthors()
RETURNS @result TABLE
(
	author_name NVARCHAR(200),
	total_sold INT,
	rnk INT
)
AS
BEGIN
	INSERT INTO @result (author_name, total_sold, rnk)
	SELECT author_name, total_sold, rnk
	FROM (
		SELECT a.full_name AS author_name,
			ISNULL(SUM(s.[count]), 0) AS total_sold,
			DENSE_RANK() OVER (ORDER BY ISNULL(SUM(s.[count]), 0) DESC) AS rnk
		FROM Author a
			JOIN Book_Author ba ON a.id = ba.author_id
			JOIN Edition e ON e.book_code = ba.book_code
			LEFT JOIN Sale s ON s.edition_id = e.id
		GROUP BY a.id, a.full_name
	) AS ranked
	WHERE rnk <= 3

	RETURN
END
GO

SELECT * FROM dbo.fn_PopularAuthors()

--Триггеры

--a) Триггер любого типа на добавление нового тиража
--книги – если у этой книги уже имеется тираж, закупленный более месяца назад,
--и он убыточен, то новый тираж не добавляется
GO

CREATE OR ALTER TRIGGER dbo.trg_EditionInsert
ON dbo.Edition
INSTEAD OF INSERT
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @book_code NVARCHAR(50),
		@purchase_price MONEY,
		@cnt INT,
		@arrival_date DATE,
		@publisher_id INT

	DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
		SELECT book_code, purchase_price, [count], arrival_date, publisher_id
		FROM inserted

	OPEN cur

	FETCH NEXT FROM cur INTO @book_code, @purchase_price, @cnt, @arrival_date, @publisher_id

	WHILE @@FETCH_STATUS = 0
	BEGIN
		IF NOT EXISTS (
			SELECT 1
			FROM Edition e
			WHERE e.book_code = @book_code
				AND e.arrival_date < DATEADD(MONTH, -1, (SELECT MAX([date]) FROM Sale))
				AND e.purchase_price * e.[count] > ISNULL(
					(SELECT SUM(s.price * s.[count] * (1 - s.discount / 100.0))
					FROM Sale s
					WHERE s.edition_id = e.id), 0)
			)
			BEGIN 
				INSERT INTO Edition (book_code, purchase_price, [count], arrival_date, publisher_id)
				VALUES (@book_code, @purchase_price, @cnt, @arrival_date, @publisher_id)
			END
		ELSE
			BEGIN
				DECLARE @msg NVARCHAR(200) = N'Тираж для книги ' + @book_code + N' не добавлен, так как у неё есть убыточный тираж старше месяца.';
				RAISERROR(@msg, 10, 1);
			END

		FETCH NEXT FROM cur INTO @book_code, @purchase_price, @cnt, @arrival_date, @publisher_id
	END

	CLOSE cur
	DEALLOCATE cur
END
GO

INSERT INTO Edition (purchase_price, [count], arrival_date, book_code, publisher_id)
VALUES 
	(500.00, 10, '2024-10-01', N'B003', 1),
	(600.00, 20, '2024-10-02', N'B013', 1),
	(650.00, 55, '2024-10-08', N'B002', 2)
SELECT * FROM Edition WHERE book_code IN (N'B003', N'B013', N'B002')

--b) Последующий триггер на изменение – запрещает
--менять цену для тиражей, которые поступили менее месяца назад
GO

CREATE OR ALTER TRIGGER dbo.trg_PriceChange
ON dbo.Edition
AFTER UPDATE
AS
BEGIN
	SET NOCOUNT ON;

	IF NOT UPDATE(purchase_price)
		RETURN

	IF EXISTS (
		SELECT 1
		FROM inserted i
			JOIN deleted d ON d.id = i.id
		WHERE i.purchase_price <> d.purchase_price
			AND i.arrival_date >= DATEADD(MONTH, -1, (SELECT MAX([date]) FROM Sale))
	)
	BEGIN
		ROLLBACK TRANSACTION
		RAISERROR('Нельзя менять цену тиража, поступившего менее месяца назад!', 16, 1)
	END
END
GO

UPDATE Edition 
SET purchase_price = 555.00 
WHERE id = 23
GO

UPDATE Edition 
SET purchase_price = 555.00 
WHERE id = 5

SELECT id, purchase_price, arrival_date FROM Edition WHERE id IN (23, 5)

--c) Замещающий триггер на операцию удаления 
--тиража – если уже есть проданные книги в этом тираже, то удаление отменяется
GO

CREATE OR ALTER TRIGGER dbo.trg_EditionDelete
ON dbo.Edition
INSTEAD OF DELETE
AS
BEGIN
	SET NOCOUNT ON;

	DELETE e
	FROM Edition e
		JOIN deleted d ON d.id = e.id
	WHERE NOT EXISTS (
		SELECT 1
		FROM Sale s
		WHERE s.edition_id = e.id
	)
END
GO

DELETE FROM Edition 
WHERE id IN (1, 2, 3, 4, 16, 21)

SELECT id, book_code FROM Edition WHERE id IN (1, 2, 3, 4, 16, 21)

GO
--Сколько книг написал автор в каждом жанре
CREATE OR ALTER FUNCTION dbo.fn_AuthorGenre(
	@author_name NVARCHAR(200)
)
RETURNS TABLE
AS
RETURN(
	SELECT g.[name],
		COUNT(*) AS books_count
	FROM Genre g
		JOIN Book_Genre bg ON g.id = bg.genre_id
		JOIN Book b ON b.code = bg.book_code
		JOIN Book_Author ba ON ba.book_code = b.code
		JOIN Author a ON a.id = ba.author_id
	WHERE a.full_name = @author_name
	GROUP BY g.id, g.[name]
)
GO

SELECT * FROM dbo.fn_AuthorGenre(
	N'Антон Чехов'
)