CREATE OR ALTER PROCEDURE dbo.PanelRegisterAccount
 @strLogin_ nvarchar(20),
 @strPassword_ nvarchar(32),
 @email nvarchar(32)
AS
BEGIN
 SET NOCOUNT ON;
 SET XACT_ABORT ON;
 DECLARE @outer int=@@TRANCOUNT, @lock int, @uid int;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @resource nvarchar(255)=N'GlobalChase:Register:'+LOWER(@strLogin_);
  EXEC @lock=sys.sp_getapplock @Resource=@resource,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 50001,'Cadastro ocupado. Tente novamente.',1;
  IF LEN(@strLogin_) NOT BETWEEN 3 AND 20 OR @strLogin_ COLLATE Latin1_General_100_BIN2 LIKE N'%[^a-zA-Z0-9_]%' OR LEN(@strPassword_)<>32
   THROW 50002,'Dados de cadastro invalidos.',1;
  IF EXISTS(SELECT 1 FROM dbo.Users WITH(UPDLOCK,HOLDLOCK) WHERE Login=@strLogin_)
   THROW 50003,'Este login ja esta em uso.',1;
  IF EXISTS(SELECT 1 FROM dbo.PanelAdminUsers WHERE Username=@strLogin_)
   THROW 50004,'Este login nao esta disponivel.',1;
  DECLARE @result TABLE(Code int);
  INSERT INTO @result EXEC dbo.US_WEB_REGISTER_ACCOUNT @strLogin_=@strLogin_,@strPassword_=@strPassword_,@email=@email;
  IF (SELECT COUNT(*) FROM @result)<>1 OR EXISTS(SELECT 1 FROM @result WHERE Code<>0 OR Code IS NULL)
   THROW 50005,'A rotina de cadastro nao confirmou a criacao.',1;
  SELECT @uid=LoginUID FROM dbo.Users WHERE Login=@strLogin_;
  IF @uid IS NULL THROW 50006,'Conta nao criada.',1;
  IF (SELECT COUNT(*) FROM dbo.Characters WHERE Login=@strLogin_)<>3 OR EXISTS(SELECT 1 FROM dbo.Characters WHERE Login=@strLogin_ AND CharType NOT IN(0,1,2))
   THROW 50007,'A criacao deve conter somente Elesis, Lire e Arme.',1;
  UPDATE dbo.Users SET gamePoint=500 WHERE LoginUID=@uid;
  UPDATE dbo.Characters SET [Level]=1,[Exp]=2020,Promotion=0 WHERE Login=@strLogin_;
  IF EXISTS(SELECT 1 FROM dbo.CashUsers WHERE Login=@strLogin_)
   UPDATE dbo.CashUsers SET Cash=0 WHERE Login=@strLogin_;
  ELSE INSERT INTO dbo.CashUsers(Login,Cash) VALUES(@strLogin_,0);
  IF EXISTS(SELECT 1 FROM dbo.VCGAVirtualCash WHERE LoginUID=@uid)
   UPDATE dbo.VCGAVirtualCash SET VCPoint=0 WHERE LoginUID=@uid;
  ELSE INSERT INTO dbo.VCGAVirtualCash(LoginUID,VCPoint) VALUES(@uid,0);
  COMMIT TRANSACTION;
  SELECT 0;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
  THROW;
 END CATCH
END;
