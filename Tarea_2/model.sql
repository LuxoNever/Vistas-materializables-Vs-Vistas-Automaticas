-- ============================================
--  1. VISTAS REQUERIDAS
-- ============================================

-- VISTA NORMAL: Ventas por sucursal
CREATE VIEW v_ventas_por_sucursal AS
SELECT 
    s.nombre AS sucursal_nombre,
    s.ciudad,
    COUNT(DISTINCT o.id_orden) AS total_ordenes,
    SUM(o.precio_total) AS ventas_totales,
    AVG(o.precio_total) AS promedio_venta,
    COUNT(DISTINCT o.dni_cliente) AS clientes_atendidos,
    COUNT(DISTINCT o.vendedor_id) AS vendedores_activos
FROM sucursales s
LEFT JOIN ordenes o ON s.nombre = o.sucursal_nombre
GROUP BY s.nombre, s.ciudad
ORDER BY ventas_totales DESC;

-- VISTA MATERIALIZADA: Ventas por sucursal
CREATE MATERIALIZED VIEW mv_ventas_por_sucursal AS
SELECT 
    s.nombre AS sucursal_nombre,
    s.ciudad,
    COUNT(DISTINCT o.id_orden) AS total_ordenes,
    SUM(o.precio_total) AS ventas_totales,
    AVG(o.precio_total) AS promedio_venta,
    COUNT(DISTINCT o.dni_cliente) AS clientes_atendidos,
    COUNT(DISTINCT o.vendedor_id) AS vendedores_activos
FROM sucursales s
LEFT JOIN ordenes o ON s.nombre = o.sucursal_nombre
GROUP BY s.nombre, s.ciudad
ORDER BY ventas_totales DESC;

-- ============================================
--  2. AGREGAR NUEVA SUCURSAL, CLIENTE Y ORDEN
-- ============================================

-- Insertar nueva sucursal
INSERT INTO sucursales (nombre, ciudad) 
VALUES ('Sucursal Norte', 'Barcelona');

-- Insertar nuevo cliente
INSERT INTO clientes (dni, nombre, direccion) 
VALUES ('87654321X', 'María García López', 'Av. Diagonal 123, Barcelona');

-- Insertar vendedor para la nueva sucursal (si no existe)
INSERT INTO vendedores (nombre) 
VALUES ('Carlos Ruiz')
ON CONFLICT (nombre) DO NOTHING;

-- Crear nueva orden en la sucursal Norte
INSERT INTO ordenes (id_orden, fecha, dni_cliente, sucursal_nombre, vendedor_id, precio_total)
VALUES (
    1001,  -- nuevo ID de orden
    CURRENT_DATE,
    '87654321X',  -- nuevo cliente
    'Sucursal Norte',
    (SELECT id FROM vendedores WHERE nombre = 'Carlos Ruiz'),
    350.75
);

-- Insertar detalle de la nueva orden
INSERT INTO detalle_orden (id_orden, producto) VALUES
(1001, 'Laptop HP 15"'),
(1001, 'Mouse inalámbrico'),
(1001, 'Funda para laptop');

-- ============================================
--  3. COMPARAR VISTAS (DEBEN SER IGUALES)
-- ============================================

-- Mostrar ambas vistas para comparar
SELECT 'VISTA NORMAL' as tipo_vista, * FROM v_ventas_por_sucursal
UNION ALL
SELECT 'VISTA MATERIALIZADA', * FROM mv_ventas_por_sucursal
ORDER BY tipo_vista, sucursal_nombre;

-- Verificación específica de la sucursal nueva
SELECT 
    'Normal' as vista,
    sucursal_nombre,
    total_ordenes,
    ventas_totales
FROM v_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte'
UNION ALL
SELECT 
    'Materializada',
    sucursal_nombre,
    total_ordenes,
    ventas_totales
FROM mv_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte';

-- ============================================
--  4. AGREGAR NUEVA ORDEN Y COMPARAR
-- ============================================

-- Insertar segunda orden en la nueva sucursal
INSERT INTO ordenes (id_orden, fecha, dni_cliente, sucursal_nombre, vendedor_id, precio_total)
VALUES (
    1002,
    CURRENT_DATE,
    '87654321X',
    'Sucursal Norte',
    (SELECT id FROM vendedores WHERE nombre = 'Carlos Ruiz'),
    899.99
);

-- Insertar detalle de la nueva orden
INSERT INTO detalle_orden (id_orden, producto) VALUES
(1002, 'Monitor 24"'),
(1002, 'Teclado mecánico');

-- Mostrar diferencias después de la segunda orden
SELECT 
    'VISTA NORMAL (actualizada)' as vista,
    sucursal_nombre,
    total_ordenes,
    ventas_totales,
    'Actualizada automáticamente' as estado
FROM v_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte'
UNION ALL
SELECT 
    'VISTA MATERIALIZADA (desactualizada)',
    sucursal_nombre,
    total_ordenes,
    ventas_totales,
    'Requiere REFRESH' as estado
FROM mv_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte';

-- ============================================
--  5. REFRESCAR VISTA MATERIALIZADA
-- ============================================

-- Refrescar la vista materializada
REFRESH MATERIALIZED VIEW mv_ventas_por_sucursal;

-- Mostrar ambas vistas después del refresh
SELECT 
    'VISTA NORMAL' as vista,
    sucursal_nombre,
    total_ordenes,
    ventas_totales,
    ROUND(promedio_venta, 2) as promedio_venta,
    clientes_atendidos,
    vendedores_activos
FROM v_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte'
UNION ALL
SELECT 
    'VISTA MATERIALIZADA (refrescada)',
    sucursal_nombre,
    total_ordenes,
    ventas_totales,
    ROUND(promedio_venta, 2),
    clientes_atendidos,
    vendedores_activos
FROM mv_ventas_por_sucursal
WHERE sucursal_nombre = 'Sucursal Norte';

-- ============================================
--  VERIFICACIÓN FINAL COMPLETA
-- ============================================

-- Mostrar todas las sucursales con ambas vistas
SELECT 
    COALESCE(n.sucursal_nombre, m.sucursal_nombre) as sucursal,
    n.total_ordenes as normal_ordenes,
    m.total_ordenes as materializada_ordenes,
    n.ventas_totales as normal_ventas,
    m.ventas_totales as materializada_ventas,
    CASE 
        WHEN n.total_ordenes = m.total_ordenes THEN '✓ Sincronizadas'
        ELSE '✗ Desincronizadas'
    END as estado
FROM v_ventas_por_sucursal n
FULL OUTER JOIN mv_ventas_por_sucursal m 
    ON n.sucursal_nombre = m.sucursal_nombre
ORDER BY sucursal;

-- Mostrar historial de la sucursal Norte
SELECT 
    'Orden ' || id_orden as orden,
    fecha,
    precio_total,
    (SELECT STRING_AGG(producto, ', ') 
     FROM detalle_orden d 
     WHERE d.id_orden = o.id_orden) as productos
FROM ordenes o
WHERE sucursal_nombre = 'Sucursal Norte'
ORDER BY id_orden;