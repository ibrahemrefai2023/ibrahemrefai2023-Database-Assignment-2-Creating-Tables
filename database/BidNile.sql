CREATE DATABASE BidNile;
GO

USE BidNile;
GO

CREATE SCHEMA Membership;
GO
CREATE SCHEMA Operations;
GO
CREATE SCHEMA Catalog;
GO
CREATE SCHEMA Sales;
GO

CREATE TABLE Membership.City
(
    CityId      INT IDENTITY(1, 1) NOT NULL,
    Name        NVARCHAR(60)       NOT NULL,
    CountryCode CHAR(2)            NOT NULL
        CONSTRAINT CK_City_CountryCode CHECK (CountryCode IN ('EG', 'SA', 'AE')),

    CONSTRAINT PK_City PRIMARY KEY (CityId),
    CONSTRAINT UQ_City_CountryCode_Name UNIQUE (CountryCode, Name)
);
GO

CREATE TABLE Membership.Member
(
    MemberId     UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT DF_Member_MemberId DEFAULT NEWID(),
    FullName     NVARCHAR(100)    NOT NULL,
    Email        VARCHAR(254)     NOT NULL
        CONSTRAINT CK_Member_Email CHECK (Email LIKE '%_@_%._%'),
    Mobile       VARCHAR(16)      NOT NULL
        CONSTRAINT CK_Member_Mobile CHECK (Mobile LIKE '+[1-9]%'
                                           AND SUBSTRING(Mobile, 2, 15) NOT LIKE '%[^0-9]%'
                                           AND LEN(Mobile) >= 8),
    NationalId   VARCHAR(20)      NOT NULL
        CONSTRAINT CK_Member_NationalId CHECK (NationalId NOT LIKE '%[^A-Za-z0-9]%'),
    BirthDate    DATE             NOT NULL,
    IsVerified   BIT              NOT NULL
        CONSTRAINT DF_Member_IsVerified DEFAULT 0,
    RegisteredAt DATETIME2(3)     NOT NULL
        CONSTRAINT DF_Member_RegisteredAt DEFAULT SYSDATETIME(),
    CityId       INT              NOT NULL,
    InvitedById  UNIQUEIDENTIFIER NULL,

    CONSTRAINT PK_Member PRIMARY KEY (MemberId),
    CONSTRAINT UQ_Member_Email UNIQUE (Email),
    CONSTRAINT UQ_Member_NationalId UNIQUE (NationalId),
    CONSTRAINT CK_Member_Age CHECK (BirthDate <= DATEADD(YEAR, -18, CAST(RegisteredAt AS DATE))),
    CONSTRAINT CK_Member_InvitedById CHECK (InvitedById <> MemberId)
);
GO

CREATE TABLE Membership.Wallet
(
    MemberId   UNIQUEIDENTIFIER NOT NULL,
    Balance    DECIMAL(12, 2)   NOT NULL
        CONSTRAINT DF_Wallet_Balance DEFAULT 0
        CONSTRAINT CK_Wallet_Balance CHECK (Balance >= 0),
    HeldAmount DECIMAL(12, 2)   NOT NULL
        CONSTRAINT DF_Wallet_HeldAmount DEFAULT 0
        CONSTRAINT CK_Wallet_HeldAmount CHECK (HeldAmount >= 0),
    Currency   CHAR(3)          NOT NULL
        CONSTRAINT DF_Wallet_Currency DEFAULT 'EGP'
        CONSTRAINT CK_Wallet_Currency CHECK (Currency LIKE '[A-Z][A-Z][A-Z]'),
    UpdatedAt  DATETIME2(3)     NOT NULL
        CONSTRAINT DF_Wallet_UpdatedAt DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Wallet PRIMARY KEY (MemberId),
    CONSTRAINT CK_Wallet_HeldAmount_Balance CHECK (HeldAmount <= Balance)
);
GO

CREATE TABLE Operations.Warehouse
(
    WarehouseId  INT IDENTITY(1, 1) NOT NULL,
    Name         NVARCHAR(80)       NOT NULL,
    Capacity     INT                NOT NULL
        CONSTRAINT CK_Warehouse_Capacity CHECK (Capacity > 0),
    CityId       INT                NOT NULL,
    Latitude     FLOAT              NOT NULL
        CONSTRAINT CK_Warehouse_Latitude CHECK (Latitude BETWEEN -90 AND 90),
    Longitude    FLOAT              NOT NULL
        CONSTRAINT CK_Warehouse_Longitude CHECK (Longitude BETWEEN -180 AND 180),
    ManagerId    UNIQUEIDENTIFIER   NULL,
    ManagerSince DATE               NULL,

    CONSTRAINT PK_Warehouse PRIMARY KEY (WarehouseId),
    CONSTRAINT UQ_Warehouse_Name UNIQUE (Name),
    CONSTRAINT CK_Warehouse_Manager CHECK ((ManagerId IS NULL AND ManagerSince IS NULL)
                                        OR (ManagerId IS NOT NULL AND ManagerSince IS NOT NULL)),
    INDEX UX_Warehouse_ManagerId UNIQUE (ManagerId) WHERE ManagerId IS NOT NULL
);
GO

CREATE TABLE Operations.Employee
(
    MemberId    UNIQUEIDENTIFIER NOT NULL,
    WarehouseId INT              NOT NULL,
    HiredOn     DATE             NOT NULL
        CONSTRAINT DF_Employee_HiredOn DEFAULT CAST(GETDATE() AS DATE),

    CONSTRAINT PK_Employee PRIMARY KEY (MemberId)
);
GO

CREATE TABLE Catalog.Category
(
    CategoryId       INT            NOT NULL,
    NameEn           VARCHAR(50)    NOT NULL,
    NameAr           NVARCHAR(50)   NULL,
    CommissionRate   DECIMAL(4, 2)  NOT NULL
        CONSTRAINT CK_Category_CommissionRate CHECK (CommissionRate BETWEEN 0 AND 30),
    ParentCategoryId INT            NULL,

    CONSTRAINT PK_Category PRIMARY KEY (CategoryId),
    CONSTRAINT UQ_Category_NameEn UNIQUE (NameEn),
    CONSTRAINT CK_Category_Parent CHECK (ParentCategoryId <> CategoryId)
);
GO

CREATE TABLE Catalog.Item
(
    ItemId         INT IDENTITY(1, 1) NOT NULL,
    Title          NVARCHAR(150)      NOT NULL,
    Description    NVARCHAR(MAX)      NULL,
    ConditionScore TINYINT            NOT NULL
        CONSTRAINT CK_Item_ConditionScore CHECK (ConditionScore BETWEEN 1 AND 10),
    Specifications JSON               NOT NULL,
    SellerId       UNIQUEIDENTIFIER   NOT NULL,
    InspectorId    UNIQUEIDENTIFIER   NULL,
    CategoryId     INT                NOT NULL,
    WarehouseId    INT                NULL,
    ListedAt       DATETIME2(3)       NOT NULL
        CONSTRAINT DF_Item_ListedAt DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Item PRIMARY KEY (ItemId),
    CONSTRAINT CK_Item_Seller_Inspector CHECK (InspectorId <> SellerId)
);
GO

CREATE TABLE Catalog.ItemPhoto
(
    ItemId  INT          NOT NULL,
    PhotoNo TINYINT      NOT NULL
        CONSTRAINT CK_ItemPhoto_PhotoNo CHECK (PhotoNo BETWEEN 1 AND 20),
    Url     VARCHAR(500) NOT NULL,
    IsMain  BIT          NOT NULL
        CONSTRAINT DF_ItemPhoto_IsMain DEFAULT 0,

    CONSTRAINT PK_ItemPhoto PRIMARY KEY (ItemId, PhotoNo),
    CONSTRAINT UQ_ItemPhoto_ItemId_Url UNIQUE (ItemId, Url)
);
GO

CREATE TABLE Sales.Auction
(
    AuctionId     INT IDENTITY(1, 1) NOT NULL,
    ItemId        INT                NOT NULL,
    StartingPrice DECIMAL(12, 2)     NOT NULL
        CONSTRAINT CK_Auction_StartingPrice CHECK (StartingPrice > 0),
    ReservePrice  DECIMAL(12, 2)     NULL,
    BidIncrement  DECIMAL(12, 2)     NOT NULL
        CONSTRAINT DF_Auction_BidIncrement DEFAULT 50.00
        CONSTRAINT CK_Auction_BidIncrement CHECK (BidIncrement > 0),
    StartsAt      DATETIMEOFFSET(0)  NOT NULL,
    EndsAt        DATETIMEOFFSET(0)  NOT NULL,
    Status        VARCHAR(20)        NOT NULL
        CONSTRAINT DF_Auction_Status DEFAULT 'Draft'
        CONSTRAINT CK_Auction_Status CHECK (Status IN ('Draft', 'Live', 'Ended', 'Cancelled')),

    CONSTRAINT PK_Auction PRIMARY KEY (AuctionId),
    CONSTRAINT CK_Auction_ReservePrice CHECK (ReservePrice >= StartingPrice),
    CONSTRAINT CK_Auction_EndsAt CHECK (EndsAt > StartsAt)
);
GO

CREATE TABLE Sales.Bid
(
    BidId     BIGINT IDENTITY(1, 1) NOT NULL,
    AuctionId INT                   NOT NULL,
    BidderId  UNIQUEIDENTIFIER      NOT NULL,
    Amount    DECIMAL(12, 2)        NOT NULL
        CONSTRAINT CK_Bid_Amount CHECK (Amount > 0),
    PlacedAt  DATETIME2(3)          NOT NULL
        CONSTRAINT DF_Bid_PlacedAt DEFAULT SYSDATETIME(),
    IpAddress VARCHAR(45)           NOT NULL,

    CONSTRAINT PK_Bid PRIMARY KEY (BidId),
    CONSTRAINT UQ_Bid_AuctionId_Amount UNIQUE (AuctionId, Amount)
);
GO

CREATE TABLE Sales.AuctionFollower
(
    MemberId   UNIQUEIDENTIFIER NOT NULL,
    AuctionId  INT              NOT NULL,
    FollowedAt DATETIME2(3)     NOT NULL
        CONSTRAINT DF_AuctionFollower_FollowedAt DEFAULT SYSDATETIME(),

    CONSTRAINT PK_AuctionFollower PRIMARY KEY (MemberId, AuctionId)
);
GO

-- 3.1
ALTER TABLE Membership.Member
    ADD CONSTRAINT FK_Member_City FOREIGN KEY (CityId)
        REFERENCES Membership.City (CityId);
GO
-- 3.1
ALTER TABLE Membership.Member
    ADD CONSTRAINT FK_Member_Member FOREIGN KEY (InvitedById)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Membership.Wallet
    ADD CONSTRAINT FK_Wallet_Member FOREIGN KEY (MemberId)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Operations.Warehouse
    ADD CONSTRAINT FK_Warehouse_City FOREIGN KEY (CityId)
        REFERENCES Membership.City (CityId);
GO
-- 3.1
ALTER TABLE Operations.Employee
    ADD CONSTRAINT FK_Employee_Member FOREIGN KEY (MemberId)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Operations.Employee
    ADD CONSTRAINT FK_Employee_Warehouse FOREIGN KEY (WarehouseId)
        REFERENCES Operations.Warehouse (WarehouseId);
GO
-- 3.1
ALTER TABLE Operations.Warehouse
    ADD CONSTRAINT FK_Warehouse_Employee FOREIGN KEY (ManagerId)
        REFERENCES Operations.Employee (MemberId);
GO
-- 3.1
ALTER TABLE Catalog.Category
    ADD CONSTRAINT FK_Category_Category FOREIGN KEY (ParentCategoryId)
        REFERENCES Catalog.Category (CategoryId);
GO
-- 3.1
ALTER TABLE Catalog.Item
    ADD CONSTRAINT FK_Item_Member FOREIGN KEY (SellerId)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Catalog.Item
    ADD CONSTRAINT FK_Item_Employee FOREIGN KEY (InspectorId)
        REFERENCES Operations.Employee (MemberId);
GO
-- 3.1
ALTER TABLE Catalog.Item
    ADD CONSTRAINT FK_Item_Category FOREIGN KEY (CategoryId)
        REFERENCES Catalog.Category (CategoryId);
GO
-- 3.1
ALTER TABLE Catalog.Item
    ADD CONSTRAINT FK_Item_Warehouse FOREIGN KEY (WarehouseId)
        REFERENCES Operations.Warehouse (WarehouseId);
GO
-- 3.1
ALTER TABLE Catalog.ItemPhoto
    ADD CONSTRAINT FK_ItemPhoto_Item FOREIGN KEY (ItemId)
        REFERENCES Catalog.Item (ItemId)
        ON DELETE CASCADE;
GO
-- 3.1
ALTER TABLE Sales.Auction
    ADD CONSTRAINT FK_Auction_Item FOREIGN KEY (ItemId)
        REFERENCES Catalog.Item (ItemId);
GO
-- 3.1
ALTER TABLE Sales.Bid
    ADD CONSTRAINT FK_Bid_Auction FOREIGN KEY (AuctionId)
        REFERENCES Sales.Auction (AuctionId);
GO
-- 3.1
ALTER TABLE Sales.Bid
    ADD CONSTRAINT FK_Bid_Member FOREIGN KEY (BidderId)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Sales.AuctionFollower
    ADD CONSTRAINT FK_AuctionFollower_Member FOREIGN KEY (MemberId)
        REFERENCES Membership.Member (MemberId);
GO
-- 3.1
ALTER TABLE Sales.AuctionFollower
    ADD CONSTRAINT FK_AuctionFollower_Auction FOREIGN KEY (AuctionId)
        REFERENCES Sales.Auction (AuctionId);
GO

-- 3.2
ALTER TABLE Membership.Member
    ADD AppLanguage CHAR(2) NOT NULL
        CONSTRAINT DF_Member_AppLanguage DEFAULT 'ar'
        CONSTRAINT CK_Member_AppLanguage CHECK (AppLanguage IN ('ar', 'en'));
GO

-- 3.3
ALTER TABLE Catalog.Item
    ADD IsFeatured BIT NOT NULL
        CONSTRAINT DF_Item_IsFeatured DEFAULT 0;
GO

-- 3.4
EXEC sp_rename 'Sales.Bid.IpAddress', 'DeviceIp', 'COLUMN';
GO
-- 3.4
ALTER TABLE Operations.Warehouse
    DROP CONSTRAINT CK_Warehouse_Capacity;
GO
-- 3.4
EXEC sp_rename 'Operations.Warehouse.Capacity', 'MaxItems', 'COLUMN';
GO
-- 3.4
ALTER TABLE Operations.Warehouse
    ADD CONSTRAINT CK_Warehouse_MaxItems CHECK (MaxItems > 0);
GO

-- 3.5
ALTER TABLE Membership.Member
    ALTER COLUMN FullName NVARCHAR(150) NOT NULL;
GO

-- 3.6
ALTER TABLE Operations.Warehouse
    DROP CONSTRAINT CK_Warehouse_MaxItems;
GO
-- 3.6
ALTER TABLE Operations.Warehouse
    ALTER COLUMN MaxItems SMALLINT NOT NULL;
GO
-- 3.6
ALTER TABLE Operations.Warehouse
    ADD CONSTRAINT CK_Warehouse_MaxItems CHECK (MaxItems > 0 AND MaxItems <= 30000);
GO

-- 3.7
ALTER TABLE Catalog.Category
    DROP CONSTRAINT CK_Category_CommissionRate;
GO
-- 3.7
ALTER TABLE Catalog.Category
    ADD CONSTRAINT CK_Category_CommissionRate CHECK (CommissionRate BETWEEN 0 AND 25);
GO

-- 3.8
ALTER TABLE Sales.Auction
    DROP CONSTRAINT CK_Auction_Status;
GO
-- 3.8
ALTER TABLE Sales.Auction
    ADD CONSTRAINT CK_Auction_Status
        CHECK (Status IN ('PendingReview', 'Draft', 'Live', 'Ended', 'Cancelled'));
GO
-- 3.8
ALTER TABLE Sales.Auction
    DROP CONSTRAINT DF_Auction_Status;
GO
-- 3.8
ALTER TABLE Sales.Auction
    ADD CONSTRAINT DF_Auction_Status DEFAULT 'PendingReview' FOR Status;
GO

-- 3.9
ALTER TABLE Sales.Auction
    ADD BuyNowPrice DECIMAL(12, 2) NULL;
GO
-- 3.9
-- WITH CHECK: BuyNowPrice is NULL in all existing rows so they all pass,
-- and the constraint stays trusted. NOCHECK is only needed when old rows break the rule.
ALTER TABLE Sales.Auction WITH CHECK
    ADD CONSTRAINT CK_Auction_BuyNowPrice CHECK (BuyNowPrice > StartingPrice);
GO

-- 3.10
ALTER TABLE Membership.Member
    ADD CONSTRAINT UQ_Member_Mobile UNIQUE (Mobile);
GO

-- 3.11
ALTER TABLE Membership.Member
    ADD VerifiedAt DATETIME2(3) NULL;
GO
-- 3.11
UPDATE Membership.Member
SET    VerifiedAt = RegisteredAt
WHERE  IsVerified = 1;
GO
-- 3.11
ALTER TABLE Membership.Member
    DROP CONSTRAINT DF_Member_IsVerified;
GO
-- 3.11
ALTER TABLE Membership.Member
    DROP COLUMN IsVerified;
GO

-- 3.12
CREATE SCHEMA Marketing;
GO
-- 3.12
ALTER SCHEMA Marketing TRANSFER Sales.AuctionFollower;
GO
