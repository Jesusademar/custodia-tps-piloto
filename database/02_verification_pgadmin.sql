-- Ejecute en tps_encomiendas después de 01_schema_pgadmin.sql.

select code, status, origin, destination, fee, balance
from v_shipment_tracking
order by created_at;

select event_type, occurred_at, note
from shipment_events e
join shipments s on s.id=e.shipment_id
where s.code='ENC000000001'
order by occurred_at;

select tablename
from pg_tables
where schemaname='public'
order by tablename;
