# Custodia TPS

Aplicación Flutter Web y API Dart para el piloto académico de gestión de encomiendas interdepartamentales. Cubre el núcleo del PDF: recepción, guía, bulto, trazabilidad, manifiestos, arribo, entrega, incidencias y controles de saldo.

## 1. Base de datos en pgAdmin

1. Abra **Query Tool** sobre la base `postgres` y ejecute `database/00_create_database_pgadmin.sql` una sola vez.
2. Actualice el nodo **Databases**. Debe aparecer `tps_encomiendas`.
3. Abra **Query Tool** para `tps_encomiendas` y ejecute `database/01_schema_pgadmin.sql` completo.
4. Ejecute `database/02_verification_pgadmin.sql` para comprobar tablas, datos iniciales y rastreo.
5. Para el escenario de exposición, ejecute `database/03_operational_seed.sql`. Crea guías ficticias, eventos, cobros, incidencias, un viaje y un manifiesto sin tocar otros datos.

El script incorpora el esquema, restricciones, disparadores de estado, validación de entrega, vista de rastreo y datos de agencias/rutas/tarifas del piloto.

## 2. API Dart

```bash
cd backend
dart pub get
DB_HOST=localhost DB_PORT=5432 DB_NAME=tps_encomiendas DB_USER=postgres DB_PASSWORD='TU_CLAVE_LOCAL' dart run bin/server.dart
```

`DB_PASSWORD` es obligatoria y no se guarda en el proyecto. El archivo `.env.example` sirve únicamente como referencia: la API lee variables del entorno para no exponer la clave de PostgreSQL.

La API queda disponible en `http://localhost:8080/api`.

## 3. Flutter Web

```bash
flutter pub get
flutter run -d chrome
```

Para una dirección distinta de API:

```bash
flutter run -d chrome --dart-define=API_URL=http://localhost:8080/api
```

## Alcance

El piloto se limita a La Paz, Cochabamba y Santa Cruz, transporte terrestre entre agencias y bultos de hasta 30 kg de peso cobrable. No cubre traslado internacional, cadena de frío, mercancías peligrosas, seguros automáticos, distribución domiciliaria, transbordos parciales, cobro por cuenta del remitente, GPS, banco ni factura fiscal.
