-- ============================================================================
-- PROYECTO FINAL: INTRODUCCIÓN A LA CIENCIA DE DATOS
-- ORIGEN: AdventureWorks2025  --->  DESTINO: DW_VENTAS
-- ============================================================================

USE master;
GO

-- 1. Eliminar DW_VENTAS anterior y crearla limpia 
IF DB_ID('DW_VENTAS') IS NOT NULL
BEGIN
    ALTER DATABASE DW_VENTAS SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DW_VENTAS;
END
GO

CREATE DATABASE DW_VENTAS;
GO

USE DW_VENTAS;
GO

-- ============================================================================
-- FASE 1: CREACIÓN DE TABLAS DIMENSIONALES Y DE HECHOS (DDL)
-- ============================================================================

-- Dimensión 1: Cliente
CREATE TABLE dbo.DimCliente (
    ClienteKey INT IDENTITY(1,1) PRIMARY KEY,
    CustomerID INT NOT NULL,
    TipoCliente VARCHAR(30) NOT NULL, -- 'Persona Natural' vs 'Tienda / Empresa'
    NombreCliente VARCHAR(150) NOT NULL
);

-- Dimensión 2: Producto
CREATE TABLE dbo.DimProducto (
    ProductoKey INT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT NOT NULL,
    NombreProducto VARCHAR(150) NOT NULL,
    Categoria VARCHAR(100) NOT NULL,
    Subcategoria VARCHAR(100) NOT NULL,
    Color VARCHAR(30) NOT NULL,
    CostoEstandar DECIMAL(18,2) NOT NULL,
    PrecioLista DECIMAL(18,2) NOT NULL
);

-- Dimensión 3: Vendedor (Incluye manejo de NULL = Venta Virtual/Online)
CREATE TABLE dbo.DimVendedor (
    VendedorKey INT IDENTITY(1,1) PRIMARY KEY,
    SalesPersonID INT NOT NULL,
    NombreVendedor VARCHAR(150) NOT NULL,
    CanalVenta VARCHAR(30) NOT NULL -- Variable derivada: 'Virtual' o 'Presencial'
);

-- Dimensión 4: Territorio (Datos geoespaciales / ubicación)
CREATE TABLE dbo.DimTerritorio (
    TerritorioKey INT IDENTITY(1,1) PRIMARY KEY,
    TerritoryID INT NOT NULL,
    Region VARCHAR(100) NOT NULL,
    CodigoPais VARCHAR(10) NOT NULL,
    Continente VARCHAR(50) NOT NULL
);

-- Tabla de Hechos Central: FactVentas
CREATE TABLE dbo.FactVentas (
    VentaKey INT IDENTITY(1,1) PRIMARY KEY,
    SalesOrderID INT NOT NULL,
    SalesOrderDetailID INT NOT NULL,
    ClienteKey INT NOT NULL FOREIGN KEY REFERENCES dbo.DimCliente(ClienteKey),
    ProductoKey INT NOT NULL FOREIGN KEY REFERENCES dbo.DimProducto(ProductoKey),
    VendedorKey INT NOT NULL FOREIGN KEY REFERENCES dbo.DimVendedor(VendedorKey),
    TerritorioKey INT NOT NULL FOREIGN KEY REFERENCES dbo.DimTerritorio(TerritorioKey),
    FechaVenta DATE NOT NULL,
    Anio INT NOT NULL,
    Mes INT NOT NULL,
    Cantidad INT NOT NULL,
    PrecioUnitario DECIMAL(18,2) NOT NULL,
    Descuento DECIMAL(18,2) NOT NULL,
    TotalVenta DECIMAL(18,2) NOT NULL,
    CostoTotal DECIMAL(18,2) NOT NULL,      -- Variable derivada 1
    UtilidadNeta DECIMAL(18,2) NOT NULL     -- Variable derivada 2
);
GO

-- ============================================================================
-- FASE 2: EXTRACCIÓN, LIMPIEZA Y CARGA DE DATOS (ETL DESDE AdventureWorks2025)
-- ============================================================================

-- 2.1 Poblar DimCliente
INSERT INTO dbo.DimCliente (CustomerID, TipoCliente, NombreCliente)
SELECT 
    c.CustomerID,
    CASE WHEN c.PersonID IS NOT NULL THEN 'Persona Natural' ELSE 'Tienda / Empresa' END AS TipoCliente,
    COALESCE(CONCAT(p.FirstName, ' ', p.LastName), s.Name, 'Cliente Sin Nombre') AS NombreCliente
FROM AdventureWorks2025.Sales.Customer c
LEFT JOIN AdventureWorks2025.Person.Person p ON c.PersonID = p.BusinessEntityID
LEFT JOIN AdventureWorks2025.Sales.Store s ON c.StoreID = s.BusinessEntityID;

-- 2.2 Poblar DimProducto
INSERT INTO dbo.DimProducto (ProductID, NombreProducto, Categoria, Subcategoria, Color, CostoEstandar, PrecioLista)
SELECT 
    pr.ProductID,
    pr.Name AS NombreProducto,
    ISNULL(pc.Name, 'Sin Categoría') AS Categoria,
    ISNULL(psc.Name, 'Sin Subcategoría') AS Subcategoria,
    ISNULL(pr.Color, 'Sin Color') AS Color,
    CAST(pr.StandardCost AS DECIMAL(18,2)),
    CAST(pr.ListPrice AS DECIMAL(18,2))
FROM AdventureWorks2025.Production.Product pr
LEFT JOIN AdventureWorks2025.Production.ProductSubcategory psc ON pr.ProductSubcategoryID = psc.ProductSubcategoryID
LEFT JOIN AdventureWorks2025.Production.ProductCategory pc ON psc.ProductCategoryID = pc.ProductCategoryID;

-- 2.3 Poblar DimVendedor (Registro -1 para Ventas Online + Vendedores Presenciales)
SET IDENTITY_INSERT dbo.DimVendedor ON;
INSERT INTO dbo.DimVendedor (VendedorKey, SalesPersonID, NombreVendedor, CanalVenta)
VALUES (-1, -1, 'Venta Online / Canal Virtual', 'Virtual');
SET IDENTITY_INSERT dbo.DimVendedor OFF;

INSERT INTO dbo.DimVendedor (SalesPersonID, NombreVendedor, CanalVenta)
SELECT 
    sp.BusinessEntityID,
    CONCAT(p.FirstName, ' ', p.LastName),
    'Presencial'
FROM AdventureWorks2025.Sales.SalesPerson sp
INNER JOIN AdventureWorks2025.Person.Person p ON sp.BusinessEntityID = p.BusinessEntityID;

-- 2.4 Poblar DimTerritorio
INSERT INTO dbo.DimTerritorio (TerritoryID, Region, CodigoPais, Continente)
SELECT 
    TerritoryID,
    Name,
    CountryRegionCode,
    [Group]
FROM AdventureWorks2025.Sales.SalesTerritory;

-- 2.5 Poblar FactVentas
INSERT INTO dbo.FactVentas (
    SalesOrderID, SalesOrderDetailID, ClienteKey, ProductoKey, VendedorKey, TerritorioKey,
    FechaVenta, Anio, Mes, Cantidad, PrecioUnitario, Descuento, TotalVenta, CostoTotal, UtilidadNeta
)
SELECT 
    soh.SalesOrderID,
    sod.SalesOrderDetailID,
    dc.ClienteKey,
    dp.ProductoKey,
    ISNULL(dv.VendedorKey, -1) AS VendedorKey, -- NULL -> -1 (Venta Virtual)
    dt.TerritorioKey,
    CAST(soh.OrderDate AS DATE) AS FechaVenta,
    YEAR(soh.OrderDate) AS Anio,
    MONTH(soh.OrderDate) AS Mes,
    sod.OrderQty AS Cantidad,
    CAST(sod.UnitPrice AS DECIMAL(18,2)) AS PrecioUnitario,
    CAST(sod.UnitPriceDiscount AS DECIMAL(18,2)) AS Descuento,
    CAST(sod.LineTotal AS DECIMAL(18,2)) AS TotalVenta,
    CAST(sod.OrderQty * dp.CostoEstandar AS DECIMAL(18,2)) AS CostoTotal,
    CAST(sod.LineTotal - (sod.OrderQty * dp.CostoEstandar) AS DECIMAL(18,2)) AS UtilidadNeta
FROM AdventureWorks2025.Sales.SalesOrderHeader soh
INNER JOIN AdventureWorks2025.Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
INNER JOIN dbo.DimCliente dc ON soh.CustomerID = dc.CustomerID
INNER JOIN dbo.DimProducto dp ON sod.ProductID = dp.ProductID
INNER JOIN dbo.DimTerritorio dt ON soh.TerritoryID = dt.TerritoryID
LEFT JOIN dbo.DimVendedor dv ON soh.SalesPersonID = dv.SalesPersonID;
GO

-- ============================================================================
-- FASE 3: AUDITORÍA DE CALIDAD DE DATOS POST-MIGRACIÓN
-- ============================================================================
SELECT 
    COUNT(*) AS Total_Registros_FactVentas,
    COUNT(DISTINCT SalesOrderID) AS Total_Ordenes_Unicas,
    SUM(CASE WHEN VendedorKey = -1 THEN 1 ELSE 0 END) AS Lineas_Venta_Virtual,
    SUM(CASE WHEN VendedorKey <> -1 THEN 1 ELSE 0 END) AS Lineas_Venta_Presencial,
    SUM(TotalVenta) AS Ingresos_Totales_USD,
    SUM(UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas;