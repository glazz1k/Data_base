USE [Main]

DROP TABLE G_Book
DROP TABLE G_Author
DROP TABLE G_Publisher
DROP TABLE G_Edition
DROP TABLE G_Sale
DROP TABLE G_Genre
DROP TABLE Wrote
DROP TABLE HasGenre
DROP TABLE Published
DROP TABLE Printed
DROP TABLE Sold

CREATE TABLE G_Book
(
	code NVARCHAR(50) PRIMARY KEY,
	title NVARCHAR(100) NOT NULL,
	year_published INT NOT NULL,
	[language] NVARCHAR(50) NOT NULL
) AS NODE;

CREATE TABLE G_Author
(
	id INT PRIMARY KEY,
	full_name NVARCHAR(200) NOT NULL,
	birthday_date DATE NOT NULL,
	country NVARCHAR(50) NOT NULL
) AS NODE;

CREATE TABLE G_Publisher
(
	id INT PRIMARY KEY,
	[name] NVARCHAR(100) NOT NULL,
	city NVARCHAR(50) NOT NULL,
	[address] NVARCHAR(200) NOT NULL,
	email NVARCHAR(200) NOT NULL UNIQUE
) AS NODE;

CREATE TABLE G_Edition
(
	id INT PRIMARY KEY,
	purchase_price MONEY NOT NULL CHECK (purchase_price > 0),
	[count] INT NOT NULL CHECK ([count] > 0),
	arrival_date DATE NOT NULL
) AS NODE;

CREATE TABLE G_Sale
(
	id INT PRIMARY KEY,
	price MONEY NOT NULL CHECK (price > 0),
	[count] INT NOT NULL CHECK ([count] > 0),
	[date] DATE NOT NULL,
	discount DECIMAL(5,2) NOT NULL CHECK (discount >= 0 AND discount <= 100) DEFAULT 0
) AS NODE;

CREATE TABLE G_Genre
(
	id INT PRIMARY KEY,
	[name] NVARCHAR(50) NOT NULL UNIQUE,
	[description] NVARCHAR(1000)
) AS NODE;

CREATE TABLE Wrote AS EDGE;
CREATE TABLE HasGenre AS EDGE;
CREATE TABLE Published AS EDGE;
CREATE TABLE Printed AS EDGE;
CREATE TABLE Sold AS EDGE;

INSERT INTO G_Book (code, title, year_published, [language])
SELECT code, title, year_published, [language] FROM Book

INSERT INTO G_Author (id, full_name, birthday_date, country)
SELECT id, full_name, birthday_date, country FROM Author

INSERT INTO G_Publisher (id, [name], city, [address], email)
SELECT id, [name], city, [address], email FROM Publisher

INSERT INTO G_Edition (id, purchase_price, [count], arrival_date)
SELECT id, purchase_price, [count], arrival_date FROM Edition

INSERT INTO G_Sale (id, price, [count], [date], discount)
SELECT id, price, [count], [date], discount FROM Sale

INSERT INTO G_Genre (id, [name], [description])
SELECT id, [name], [description] FROM Genre

INSERT INTO Wrote
SELECT
	(SELECT $node_id FROM G_Author WHERE id = ba.author_id),
	(SELECT $node_id FROM G_Book WHERE code = ba.book_code)
FROM Book_Author ba;

INSERT INTO HasGenre
SELECT
	(SELECT $node_id FROM G_Book WHERE code = bg.book_code),
	(SELECT $node_id FROM G_Genre WHERE id = bg.genre_id)
FROM Book_Genre bg;

INSERT INTO Printed
SELECT
	(SELECT $node_id FROM G_Book WHERE code = e.book_code),
	(SELECT $node_id FROM G_Edition WHERE id = e.id)
FROM Edition e;

INSERT INTO Published
SELECT
	(SELECT $node_id FROM G_Publisher WHERE id = e.publisher_id),
	(SELECT $node_id FROM G_Edition WHERE id = e.id)
FROM Edition e;

INSERT INTO Sold
SELECT
	(SELECT $node_id FROM G_Edition WHERE id = s.edition_id),
	(SELECT $node_id FROM G_Sale WHERE id = s.id)
FROM Sale s;

SELECT * FROM G_Book
SELECT * FROM G_Author
SELECT * FROM G_Genre
SELECT * FROM G_Edition
SELECT * FROM G_Publisher
SELECT * FROM G_Sale
SELECT * FROM Wrote
SELECT * FROM HasGenre
SELECT * FROM Printed
SELECT * FROM Published
SELECT * FROM Sold


-- a) Выдать список книг Л.Н.Толстого, поступивших в продажу в годы его юбилеев (род. в 1828г.)

SELECT b.code, b.title, e.arrival_date, e.id AS edition_id
FROM G_Book b, G_Author a, G_Edition e, Wrote w, Printed p
WHERE MATCH(a-(w)->b-(p)->e)
	AND a.full_name = N'Лев Толстой'
	AND (YEAR(e.arrival_date) - 1828) % 10 = 0
	AND YEAR(e.arrival_date) > 1828
ORDER BY e.arrival_date

-- b) Найти наиболее популярные жанры за последний месяц 
-- (все тиражи, поступившие не более месяца назад, уже распроданы)

SELECT g.[name] AS genre,
    COUNT(DISTINCT e.id) AS editions_count,
    SUM(s.[count]) AS total_sold
FROM G_Genre g, HasGenre hg, G_Book b, G_Edition e, G_Sale s, Printed p, Sold sld
WHERE MATCH(g<-(hg)-b-(p)->e-(sld)->s)
	AND e.arrival_date >= DATEADD(MONTH, -1, (SELECT MAX([date]) FROM G_Sale))
GROUP BY g.id, g.[name]
HAVING NOT EXISTS (
		SELECT 1
		FROM G_Genre g2, G_Edition e2, G_Book b2, HasGenre hg2, Printed p2
		WHERE MATCH(g2<-(hg2)-b2-(p2)->e2)
			AND g2.id = g.id
			AND e2.arrival_date >= DATEADD(MONTH, -1, (SELECT MAX([date]) FROM G_Sale))
			AND ISNULL((
				SELECT SUM(s2.[count])
				FROM Sold sld2, G_Sale s2
				WHERE MATCH(e2-(sld2)->s2)
			), 0) < e2.[count]
)
ORDER BY total_sold DESC

-- c) Найти тиражи книг с минимальной и максимальной
-- торговой наценкой (вывести: книга, номер тиража, издательство, наценка)

WITH EditionMarkup AS (
    SELECT b.title,
        e.id AS edition_id,
        pshr.[name] AS publisher,
        (AVG(s.price) - e.purchase_price) / e.purchase_price * 100 AS markup
    FROM G_Edition e, G_Book b, G_Publisher pshr, G_Sale s, Printed p, Published pb, Sold sld
	WHERE MATCH(pshr-(pb)->e<-(p)-b AND e-(sld)->s)
    GROUP BY b.title, e.id, pshr.[name], e.purchase_price
)
SELECT *
FROM EditionMarkup
WHERE markup = (SELECT MIN(markup) FROM EditionMarkup)
    OR markup = (SELECT MAX(markup) FROM EditionMarkup)
ORDER BY markup DESC, title DESC

-- d) Определить убыточные тиражи, поступившие более года назад (издательство, книга, номер тиража, убыток)

WITH EditionProfit AS (
    SELECT b.title AS book,
        pshr.[name] AS publisher,
        e.id AS edition_id,
        e.purchase_price * e.[count] - ISNULL((
            SELECT SUM(s.[count] * s.price * (1 - s.discount/100.0))
            FROM Sold sld, G_Sale s
            WHERE MATCH(e-(sld)->s)
        ), 0) AS loss
    FROM G_Edition e, G_Book b, G_Publisher pshr, Printed p, Published pb
    WHERE MATCH(pshr-(pb)->e<-(p)-b)
		AND e.arrival_date < DATEADD(YEAR, -1, (SELECT MAX([date]) FROM G_Sale))
)
SELECT book, edition_id, publisher,
    CAST(loss AS DECIMAL(10,2)) AS loss
FROM EditionProfit
WHERE loss > 0
ORDER BY loss DESC

-- e) Найти самую продаваемую книгу (наибольшее кол-во проданных экземпляров во всех тиражах)

WITH BookSales AS (
    SELECT b.code, SUM(s.[count]) AS sold_count
    FROM G_Book b, G_Edition e, G_Sale s, Printed p, Sold sld
    WHERE MATCH(b-(p)->e-(sld)->s)
    GROUP BY b.code
)
SELECT /* TOP 1 WITH TIES */ b.code, b.title, ISNULL(bs.sold_count, 0) AS total_sold
FROM G_Book b
    LEFT JOIN BookSales bs ON b.code = bs.code
ORDER BY total_sold DESC