USE [Main]

-- Задание 2 (Первое окно)

-- READ UNCOMMITTED (Потерянные изменения)
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

-- 1. Начало
BEGIN TRANSACTION
	SELECT price FROM Sale WHERE id = 1

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

	UPDATE Sale SET price = 1000.00 WHERE id = 1
COMMIT TRANSACTION
-- 3. Конец (переходим ко второму окну)


-- READ UNCOMMITTED (Грязное чтение)
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

-- 1. Начало
BEGIN TRANSACTION
	UPDATE Sale SET price = 9999.00 WHERE id = 1

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

ROLLBACK TRANSACTION
-- 3. Конец

-- Итог: Во втором окне будут прочитаны откатанные данные

-- Итог READ UNCOMMITTED: Самый слабый уровень изоляции, разрешающий читать
-- не сохранённые изменения других пользователей


-- READ COMMITTED (Грязное чтение)
SET TRANSACTION ISOLATION LEVEL READ COMMITTED

-- 1. Начало
BEGIN TRANSACTION
	UPDATE Sale SET price = 9999.00 WHERE id = 1

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

ROLLBACK TRANSACTION
-- 3. Конец

-- Итог: Второе окно заблокируется, пока первое не выполнит rollback.
-- Данные во втором окне появятся лишь тогда, когда завершится транзакция в первом


-- READ COMMITTED (Неповторяющееся чтение)
SET TRANSACTION ISOLATION LEVEL READ COMMITTED

-- 1. Начало
BEGIN TRANSACTION
	SELECT price FROM Sale WHERE id = 1

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

	SELECT price FROM Sale WHERE id = 1
COMMIT TRANSACTION
-- 3. Конец

-- Итог: Во втором селекте данные будут отличаться от первого, т.к. между селектами
-- произошло обновление цены для id = 1 во втором окне

-- Итог READ COMMITTED: Уровень изоляции по умолчанию, запрещающий читать
-- не сохранённые изменения других пользователей


-- REPEATABLE READ (Неповторяющееся чтение)
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ

-- 1. Начало
BEGIN TRANSACTION
	SELECT price FROM Sale WHERE id = 1

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

	SELECT price FROM Sale WHERE id = 1
COMMIT TRANSACTION
-- 3. Конец

-- Итог: Во втором селекте данные НЕ будут отличаться от первого, т.к. изменение
-- значения во втором окне ставится на паузу до момента завершения транзакции
-- в первом


-- REPEATABLE READ (Фантом)
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ

-- 1. Начало
BEGIN TRANSACTION
	SELECT * FROM Sale WHERE price > 1000.00

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

	SELECT * FROM Sale WHERE price > 1000.00
COMMIT TRANSACTION
-- 3. Конец

-- Итог: Во втором селекте появится новое "фантомное" значение, которое
-- добавилось благодаря вставке во втором окне

-- Итог REPEATABLE READ: гарантирует, что если внутри одной транзакции
-- будут дважды прочитаны одни и те же строки, они гарантированно
-- не изменятся и не будут удалены другими пользователями


-- SERIALIZABLE (Фантом)
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE

-- 1. Начало
BEGIN TRANSACTION
	SELECT * FROM Sale WHERE price > 1000.00

	-- 1. Конец (переходим ко второму окну)
	-- 3. Начало

	SELECT * FROM Sale WHERE price > 1000.00
COMMIT TRANSACTION
-- 3. Конец

-- Итог: Во втором селекте НЕ появится новое "фантомное" значение, добавление
-- нового значения во втором окне завершится лишь тогда, когда завершится
-- выполнение транзакции в первом

-- Итог SERIALIZABLE: гарантирует, что параллельные транзакции выполнятся так,
-- словно шли строго по очереди (т.е. одна за другой)