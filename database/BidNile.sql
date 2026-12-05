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
