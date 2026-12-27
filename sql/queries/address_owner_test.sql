USE pati_db;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE addresses
    SET user_id = (SELECT id FROM users WHERE email = N'ayse.demir@patiizi.example')
    WHERE title = N'Ev'
      AND user_id = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT ERROR_NUMBER() AS hata_no, ERROR_MESSAGE() AS hata_mesaji;
END CATCH;