# Grocery Billing System

A Windows desktop point-of-sale application for small grocery stores.
C# / .NET 6 Windows Forms with a SQL Server database. One Visual Studio project, organised in layers.

## 1. Create the database (SQL Server Management Studio)

1. Open **SSMS** and connect to your SQL Server instance.
2. `File > Open > File...` and choose **`DatabaseScript.sql`** (in this folder).
3. Press **F5**. The script creates the database `GroceryBillingDB`, all tables, constraints,
   indexes and views, and loads demo data (43 products, 8 users, 42 sales).
4. The "Messages" tab should end with `GroceryBillingDB created successfully.`

Running the script again rebuilds the tables and restores the demo data.

## 2. Run the application

1. Open **`GroceryBillingSystem.sln`** in Visual Studio (there is only this one solution file).
2. Press **F5**. Visual Studio downloads the two NuGet packages on first build (internet needed once).

The connection string is in `GroceryBillingSystem/App.config` (default `Server=localhost`).
If your server has another name, for example SQL Server Express (`.\SQLEXPRESS`), either change it there
or just start the app: if it cannot connect it tries the common names automatically and otherwise
opens a small dialog where you can type the server name.

### Demo logins

| Username   | Password      | Role          |
|------------|---------------|---------------|
| `admin`    | `Admin@123`   | Administrator |
| `cashier1` | `Cashier@123` | Cashier       |
| `cashier2` | `Cashier@123` | Cashier       |

Try the billing screen with barcode `8901234567890` (Rice 5kg), `8901111222333` (Milk 1L),
`8902223344556` (Sandwich Bread) or `8903334455667` (Sugar 1kg). Product IDs such as `P001` also work.

## Features

* **Login** with salted PBKDF2-SHA256 password hashes, role based dashboards (Administrator / Cashier).
* **Billing**: barcode/ID entry, quantity, discount % (all items or the selected item), tax %, stock checks,
  shortcuts F2 enter item, F3 discount, F4 generate bill, F5 print receipt, F6 clear bill.
* **Payment** (Cash / Card / Online, change, notes) and a **receipt preview** that can be printed or saved
  as PDF ("Microsoft Print to PDF"). Invoice numbers look like `INV-20261015-001`. Saving a sale
  (invoice, items, stock reduction) is one database transaction: stored completely or not at all.
* **Product management**: add, update, delete, search. A product that already appears on invoices is
  hidden instead of deleted, so the sales history stays correct.
* **User management**: add, update, deactivate, reset password, roles (one active administrator is always kept).
* **Low stock alert** with filters, search and printing.
* **Sales report** by date range (Today / This Week / This Month), totals, double-click a row for its receipt.
* **Change password** from the user menu in the header.
* Shop name, address and phone printed on receipts come from `App.config` (`StoreName`, `StoreAddress`, `StorePhone`).

## Project layout (`GroceryBillingSystem/`)

| Folder | Purpose |
|---|---|
| `Models` | Entity classes (User, Product, Category, Sale, SaleItem) |
| `DataAccess` | ADO.NET repositories and `DatabaseConfig` (Microsoft.Data.SqlClient) |
| `BusinessLogic` | Services, validation, `BillingCalculator`, `PasswordHasher` |
| `Forms` | The 13 screens and dialogs. Each has `FrmX.cs` (logic) and `FrmX.Designer.cs` (layout, opens in the Visual Studio designer) |
| `UI` | Shared look: theme, icons, custom controls, receipt drawing |
| `Resources` | Logo and application icon |

Money rules (`BillingCalculator`): `discount = qty x price x disc%`, `tax = (gross - discount) x tax%`,
`line total = gross - discount + tax`, every amount rounded to 2 decimals.

## Editing the screens in Visual Studio

Double-click any form in `Forms` (for example `FrmLogin.cs`) to open it in the **Design** view and move, resize or restyle
the controls. **Build the project once first** (Build > Build Solution): the custom controls (rounded buttons, panels, text
boxes, dashboard cards, header bars) are part of this project and only appear in the designer after a build.
Things filled in while the program runs (the logged-in user's name, table rows, the links on the right of the blue header,
the receipt itself) are not shown in the designer; they are added by the code in `FrmX.cs`.

## Troubleshooting

* **"Cannot connect to SQL Server"** - make sure the *SQL Server* service is running (Services app) and
  enter the server name shown in the SSMS "Connect to Server" window.
* **"database GroceryBillingDB does not exist"** - run `DatabaseScript.sql` in SSMS (step 1).
* **".NET runtime not found"** - install the *.NET Desktop Runtime* (6 or newer) from
  https://dotnet.microsoft.com/download.
