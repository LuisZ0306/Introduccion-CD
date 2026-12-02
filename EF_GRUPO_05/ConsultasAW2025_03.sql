USE DW_VENTAS;
GO

-- A. TOP 5 VENDEDORES CON MAYORES INGRESOS 
SELECT TOP 5
    dv.SalesPersonID AS Codigo_Vendedor,
    dv.NombreVendedor,
    COUNT(DISTINCT fv.SalesOrderID) AS Ordenes_Cerradas,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD,
    CAST(AVG(fv.TotalVenta) AS DECIMAL(18,2)) AS Venta_Promedio_USD
FROM dbo.FactVentas fv
INNER JOIN dbo.DimVendedor dv ON fv.VendedorKey = dv.VendedorKey
WHERE dv.VendedorKey <> -1
GROUP BY dv.SalesPersonID, dv.NombreVendedor
ORDER BY Ingresos_USD DESC;

-- B. RESUMEN COMPLETO POR CATEGORÍA Y CANAL 
SELECT 
    dp.Categoria,
    dv.CanalVenta,
    SUM(fv.Cantidad) AS Unidades,
    SUM(fv.TotalVenta) AS Ingresos_USD,
    SUM(fv.UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas fv
INNER JOIN dbo.DimProducto dp ON fv.ProductoKey = dp.ProductoKey
INNER JOIN dbo.DimVendedor dv ON fv.VendedorKey = dv.VendedorKey
GROUP BY dp.Categoria, dv.CanalVenta
ORDER BY dp.Categoria, Ingresos_USD DESC;

-- C. EVOLUCIÓN ANUAL DE VENTAS Y UTILIDAD 
SELECT 
    Anio,
    COUNT(DISTINCT SalesOrderID) AS Ordenes,
    SUM(TotalVenta) AS Ingresos_USD,
    SUM(UtilidadNeta) AS Utilidad_Neta_USD
FROM dbo.FactVentas
GROUP BY Anio
ORDER BY Anio;