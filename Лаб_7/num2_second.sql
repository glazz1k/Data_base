USE [Main]

-- Задание 2 (Второе окно)

-- READ UNCOMMITTED (Потерянные изменения)
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

-- 2. Начало
BEGIN TRANSACTION
	SELECT price FROM Sale WHERE id = 1

	-- 2. Конец (переходим к первому окну)
	-- 4. Начало

	UPDATE Sale SET price = 1100.00 WHERE id = 1
COMMIT TRANSACTION
-- 4. Конец

--Итог: цена станет 1100, а не 1000. Т.е. обновление первого окна потеряно


-- READ UNCOMMITTED (Грязное чтение)
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

-- 2. Начало
SELECT price FROM Sale WHERE id = 1
-- 2. Конец (переходим к первому окну)


-- READ COMMITTED (Грязное чтение)
SET TRANSACTION ISOLATION LEVEL READ COMMITTED

-- 2. Начало
SELECT price FROM Sale WHERE id = 1
-- 2. Конец (переходим к первому окну)


-- READ COMMITTED (Неповторяющееся чтение)
SET TRANSACTION ISOLATION LEVEL READ COMMITTED

-- 2. Начало
BEGIN TRANSACTION
	UPDATE Sale SET price = 1500.00 WHERE id = 1
COMMIT TRANSACTION
-- 2. Конец (переходим к первому окну)


-- REPEATABLE READ (Неповторяющееся чтение)
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ

-- 2. Начало
BEGIN TRANSACTION
	UPDATE Sale SET price = 1500.00 WHERE id = 1
COMMIT TRANSACTION
-- 2. Конец (переходим к первому окну)


-- REPEATABLE READ (Фантом)
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ

-- 2. Начало
BEGIN TRANSACTION
	INSERT INTO Sale (price, [count], [date], discount, edition_id)
	VALUES (2000.00, 5, '2024-05-05', 0, 1)
COMMIT TRANSACTION
-- 2. Конец (переходим к первому окну)


-- SERIALIZABLE (Фантом)
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE

-- 2. Начало
BEGIN TRANSACTION
	INSERT INTO Sale (price, [count], [date], discount, edition_id)
	VALUES (2000.00, 5, '2024-05-05', 0, 1)
COMMIT TRANSACTION
-- 2. Конец (переходим к первому окну)