# NOTES

## 1. Schemas

- Membership: City, Member, Wallet. The members, where they live and their wallets.
- Operations: Warehouse, Employee. Warehouses and the staff working in them.
- Catalog: Category, Item, ItemPhoto. The things being sold.
- Sales: Auction, Bid, AuctionFollower. The auctions and bidding.

In 3.12 AuctionFollower moved to a new schema Marketing because marketing now owns this data.

## 2. Relationships

- 1:1: Member - Wallet and Member - Employee. Wallet.MemberId and Employee.MemberId are the PK and also a FK to Member, so a member can't have two wallets.
- 1:N: City - Member, City - Warehouse, Category - Item, Member - Item (seller), Employee - Item (inspector), Warehouse - Item, Warehouse - Employee, Item - Auction, Auction - Bid. The FK is on the many side.
- M:N: Member - Auction in two ways. Bid (has its own BIGINT PK because a member can bid many times on the same auction) and AuctionFollower (composite PK MemberId + AuctionId because a member can't follow the same auction twice).
- Recursive: Member.InvitedById -> Member.MemberId (who invited who) and Category.ParentCategoryId -> Category.CategoryId (category tree, NULL for top level).
- Circular: Employee.WarehouseId -> Warehouse (works in) and Warehouse.ManagerId -> Employee (manages). ManagerId is nullable and has a filtered unique index so one person manages one warehouse at most.
- Weak entity: ItemPhoto. PK is (ItemId, PhotoNo) and the FK to Item is ON DELETE CASCADE.

Item has two FKs to people: SellerId -> Member and InspectorId -> Employee, with a CHECK that they are not the same.

## 3. Data types

- GUID for members: the mobile app creates the ID on the phone before it reaches the server, so it has to be unique everywhere, not a running number. DEFAULT NEWID() is used when the app doesn't send one.
- BIGINT for bids: INT max is about 2.1 billion and the bids will pass that in a few years.
- FLOAT for GPS: coordinates are approximate values with many decimals, small rounding doesn't matter.
- DECIMAL for money: money must be exact, FLOAT can't store values like 0.1 exactly. DECIMAL(12,2) fits 9,999,999,999.99.
- DATETIMEOFFSET for auctions: members are in +02:00, +03:00 and +04:00. Keeping the offset makes the start and end the same moment for everyone and makes EndsAt > StartsAt correct.

## 4. Circular relationship in CREATE TABLE

A FK can only reference a table that already exists. Warehouse needs Employee and Employee needs Warehouse, so whichever is created first, the other one isn't there yet. So the tables are created first and the FKs are added later with ALTER TABLE (3.1). Same with the data: the warehouse is added with no manager, then the employees, then the manager is set.

## 5. Order of filling the tables

1. City
2. Member (members who invited others first)
3. Wallet
4. Warehouse (without ManagerId)
5. Employee
6. Warehouse: set ManagerId and ManagerSince
7. Category (parents 100, 200, 300 first)
8. Item
9. ItemPhoto
10. Auction
11. Bid
12. AuctionFollower

Because the FKs are already on, a parent row has to exist before the child row that points to it.

## 6. Errors in 3.6 and 3.11

3.6: changing MaxItems to SMALLINT gave:

```
Msg 5074: The object 'CK_Warehouse_MaxItems' is dependent on column 'MaxItems'.
Msg 4922: ALTER TABLE ALTER COLUMN MaxItems failed because one or more objects access this column.
```

The CHECK uses the column. Fix: drop the CHECK, alter the column to SMALLINT NOT NULL (max 32,767; TINYINT is only 255), then add the CHECK again with > 0.

In 3.4 renaming Capacity also failed on SQL Server 2025 (Msg 15336, the column participates in enforced dependencies) because of the same CHECK, so I dropped it, renamed and added it again as CK_Warehouse_MaxItems.

3.11: dropping IsVerified gave:

```
Msg 5074: The object 'DF_Member_IsVerified' is dependent on column 'IsVerified'.
Msg 4922: ALTER TABLE DROP COLUMN IsVerified failed because one or more objects access this column.
```

The DEFAULT constraint is attached to the column. Fix: copy verified members to VerifiedAt first, drop DF_Member_IsVerified, then drop the column.

## 7. Trace [1, 2, 3, 4]

| i | nums | prefix | suffix | answer |
|---|------|--------|--------|--------|
| 0 | 1 | 1 | 24 | 24 |
| 1 | 2 | 1 | 12 | 12 |
| 2 | 3 | 2 | 4 | 8 |
| 3 | 4 | 6 | 1 | 6 |

Answer = [24, 12, 8, 6]

O(1) version: first pass answer = [1, 1, 2, 6], then from the right with suffix = 1:

| i | answer before | suffix | answer after | new suffix |
|---|---------------|--------|--------------|------------|
| 3 | 6 | 1 | 6 | 4 |
| 2 | 2 | 4 | 8 | 12 |
| 1 | 1 | 12 | 12 | 24 |
| 0 | 1 | 24 | 24 | 24 |
