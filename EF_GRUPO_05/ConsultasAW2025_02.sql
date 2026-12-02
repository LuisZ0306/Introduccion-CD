-- ============================================================================
-- SCRIPT 02: ANÁLISIS ESTADÍSTICO DESCRIPTIVO E INDICADORES DE NEGOCIO
-- BASE DE DATOS: DW_VENTAS
-- ============================================================================
USE DW_VENTAS;
GO

-- 1. ESTADÍSTICA DESCRIPTIVA 
SELECT 
    COUNT(*) AS N_Transacciones,
    CAST(AVG(TotalVenta) AS DECIMAL(18,2)) AS Media_Venta_USD,
    (SELECT DISTINCT CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY TotalVenta) OVER () AS DECIMAL(18,2)) FROM dbo.FactVentas) AS Mediana_Venta_USD,
    (SELECT TOP 1 TotalVenta FROM dbo.FactVentas GROUP BY TotalVenta ORDER BY COUNT(*) DESC) AS Moda_Venta_USD,
    CAST(STDEV(TotalVenta) AS DECIMAL(18,2)) AS Desviacion_Estandar_USD,
    CAST(VAR(TotalVenta) AS DECIMAL(18,2)) AS Varianza,
    MIN(TotalVenta) AS Minimo_USD,
    MAX(TotalVenta) AS Maximo_USD,
    CAST(AVG(UtilidadNeta) AS DECIMAL(18,2)) AS Media_Utilidad_USD
FROM dbo.FactVentas;
GO

-- 2. COMPARATIVA ESTRATÉGICA POR CANAL: VIRTUAL VS. PRESENCIAL (Hallazgo clave)
SELECT 
    dv.CanalVenta,
    COUNT(DISTINCT fv.SalesOrderID) AS Total_Ordenes,
    SUM(fv.Cantidad) AS Unidades_Vendidas,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD,
    CAST(AVG(fv.TotalVenta) AS DECIMAL(18,2)) AS Ticket_Promedio_Linea_USD,
    CAST(SUM(fv.TotalVenta) * 100.0 / (SELECT SUM(TotalVenta) FROM dbo.FactVentas) AS DECIMAL(5,2)) AS Participacion_Ingresos_Pct
FROM dbo.FactVentas fv
INNER JOIN dbo.DimVendedor dv ON fv.VendedorKey = dv.VendedorKey
GROUP BY dv.CanalVenta
ORDER BY Ingresos_USD DESC;
GO

-- 3. RANKING TOP 5 VENDEDORES PRESENCIALES (¿Qué vendedor genera más ingresos?)
SELECT TOP 5
    dv.SalesPersonID AS Codigo_Vendedor,
    dv.NombreVendedor,
    COUNT(DISTINCT fv.SalesOrderID) AS Ordenes_Cerradas,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD,
    CAST(AVG(fv.TotalVenta) AS DECIMAL(18,2)) AS Venta_Promedio_USD,
    CAST(STDEV(fv.TotalVenta) AS DECIMAL(18,2)) AS Desviacion_Estandar_USD
FROM dbo.FactVentas fv
INNER JOIN dbo.DimVendedor dv ON fv.VendedorKey = dv.VendedorKey
WHERE dv.VendedorKey <> -1
GROUP BY dv.SalesPersonID, dv.NombreVendedor
ORDER BY Ingresos_USD DESC;
GO

-- 4. ANÁLISIS MULTIVARIADO: CATEGORÍA DE PRODUCTO POR CANAL
SELECT 
    dp.Categoria,
    dv.CanalVenta,
    SUM(fv.Cantidad) AS Unidades_Vendidas,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas fv
INNER JOIN dbo.DimProducto dp ON fv.ProductoKey = dp.ProductoKey
INNER JOIN dbo.DimVendedor dv ON fv.VendedorKey = dv.VendedorKey
GROUP BY dp.Categoria, dv.CanalVenta
ORDER BY dp.Categoria, Ingresos_USD DESC;
GO

-- 5. EVOLUCIÓN TEMPORAL ANUAL (2022 - 2025)
SELECT 
    Anio,
    COUNT(DISTINCT SalesOrderID) AS Ordenes,
    SUM(TotalVenta) AS Ingresos_USD,
    SUM(UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas
GROUP BY Anio
ORDER BY Anio;
GO

-- 6. ANÁLISIS GEOESPACIAL / TERRITORIAL
SELECT 
    dt.Continente,
    dt.Region,
    COUNT(DISTINCT fv.SalesOrderID) AS Ordenes,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas fv
INNER JOIN dbo.DimTerritorio dt ON fv.TerritorioKey = dt.TerritorioKey
GROUP BY dt.Continente, dt.Region
ORDER BY Ingresos_USD DESC;
GO