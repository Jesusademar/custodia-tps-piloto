-- Escenario operativo ficticio para exposición académica.
-- Ejecute una sola vez en tps_encomiendas. Es idempotente por código de guía.

insert into customers(full_name, document, phone) values
  ('María Fernanda Quispe', 'SIM-1001', '72011001'),
  ('Carlos Andrés Rojas', 'SIM-1002', '72011002'),
  ('Daniela Flores', 'SIM-1003', '72011003'),
  ('Jorge Luis Mendoza', 'SIM-1004', '72011004'),
  ('Verónica Salazar', 'SIM-1005', '72011005'),
  ('Miguel Ángel Paredes', 'SIM-1006', '72011006'),
  ('Paola Gutiérrez', 'SIM-1007', '72011007'),
  ('Ricardo Villarroel', 'SIM-1008', '72011008'),
  ('Andrea Mamani', 'SIM-1009', '72011009'),
  ('Gabriel Soria', 'SIM-1010', '72011010'),
  ('Lucía Arce', 'SIM-1011', '72011011'),
  ('Esteban Herrera', 'SIM-1012', '72011012'),
  ('Natalia Choque', 'SIM-1013', '72011013'),
  ('Pablo Cárdenas', 'SIM-1014', '72011014'),
  ('Sofía Medina', 'SIM-1015', '72011015'),
  ('Diego Valencia', 'SIM-1016', '72011016'),
  ('Elena Torrico', 'SIM-1017', '72011017'),
  ('Marco Beltrán', 'SIM-1018', '72011018'),
  ('Valeria Núñez', 'SIM-1019', '72011019'),
  ('Fernando Aguilar', 'SIM-1020', '72011020')
on conflict(document) do nothing;

with guide_data(code, sender_document, recipient_document, origin, destination, weight, fee, target_status, hours_ago) as (
  values
    ('ENC000000003','SIM-1001','SIM-1002','La Paz','Cochabamba',4.20,20.00,'ASIGNADA',20),
    ('ENC000000004','SIM-1003','SIM-1004','Cochabamba','Santa Cruz',7.50,25.00,'EN_TRANSITO',18),
    ('ENC000000005','SIM-1005','SIM-1006','Santa Cruz','La Paz',3.00,20.00,'DISPONIBLE',16),
    ('ENC000000006','SIM-1007','SIM-1008','La Paz','Santa Cruz',9.00,28.00,'EN_TRANSITO',14),
    ('ENC000000007','SIM-1009','SIM-1010','Cochabamba','La Paz',5.50,21.00,'PENDIENTE_CONCILIACION',12),
    ('ENC000000008','SIM-1011','SIM-1012','Santa Cruz','Cochabamba',2.00,20.00,'RECIBIDA',10),
    ('ENC000000009','SIM-1013','SIM-1014','La Paz','Cochabamba',6.20,23.00,'DISPONIBLE',9),
    ('ENC000000010','SIM-1015','SIM-1016','Cochabamba','Santa Cruz',8.00,26.00,'ASIGNADA',8),
    ('ENC000000011','SIM-1017','SIM-1018','Santa Cruz','La Paz',4.80,20.00,'EN_TRANSITO',7),
    ('ENC000000012','SIM-1019','SIM-1020','La Paz','Santa Cruz',3.70,20.00,'ENTREGADA',30)
)
insert into shipments(code, created_at, sender_id, recipient_id, route_id, tariff_id, fee, payment_mode)
select g.code, now() - make_interval(hours => g.hours_ago), s.id, rcp.id, r.id, t.id, g.fee,
       case when g.code in ('ENC000000007','ENC000000010') then 'DESTINO' else 'ORIGEN' end
from guide_data g
join customers s on s.document=g.sender_document
join customers rcp on rcp.document=g.recipient_document
join agencies ao on ao.city=g.origin
join agencies ad on ad.city=g.destination
join routes r on r.origin_agency_id=ao.id and r.destination_agency_id=ad.id
join lateral (select id from tariffs where route_id=r.id and active order by id limit 1) t on true
on conflict(code) do nothing;

with weights(code, weight) as (
  values ('ENC000000003',4.20),('ENC000000004',7.50),('ENC000000005',3.00),
         ('ENC000000006',9.00),('ENC000000007',5.50),('ENC000000008',2.00),
         ('ENC000000009',6.20),('ENC000000010',8.00),('ENC000000011',4.80),('ENC000000012',3.70)
)
insert into packages(shipment_id, description, weight_kg, billable_weight_kg)
select s.id, 'Encomienda terrestre registrada para piloto', w.weight, w.weight
from weights w join shipments s on s.code=w.code
where not exists (select 1 from packages p where p.shipment_id=s.id);

-- Cobros reales simulados: dos guías quedan con saldo para la conciliación.
insert into payments(shipment_id, amount, method, reference, user_id)
select s.id,
       case when s.code='ENC000000007' then 10.00 when s.code='ENC000000010' then 0 else s.fee end,
       case when s.code in ('ENC000000004','ENC000000006') then 'TRANSFERENCIA' else 'EFECTIVO' end,
       'REC-' || s.code,
       (select id from app_users where login='agente.lp')
from shipments s
where s.code between 'ENC000000003' and 'ENC000000012'
  and s.code <> 'ENC000000010'
  and not exists (select 1 from payments p where p.shipment_id=s.id);

do $$
declare
  guide record;
  origin_id bigint;
  destination_id bigint;
  agent_id bigint;
begin
  select id into agent_id from app_users where login='agente.lp';
  for guide in
    select s.id, s.code, s.created_at, s.status,
           ao.id as origin_agency_id, ad.id as destination_agency_id,
           case s.code
             when 'ENC000000003' then 'ASIGNADA'
             when 'ENC000000004' then 'EN_TRANSITO'
             when 'ENC000000005' then 'DISPONIBLE'
             when 'ENC000000006' then 'EN_TRANSITO'
             when 'ENC000000007' then 'PENDIENTE_CONCILIACION'
             when 'ENC000000008' then 'RECIBIDA'
             when 'ENC000000009' then 'DISPONIBLE'
             when 'ENC000000010' then 'ASIGNADA'
             when 'ENC000000011' then 'EN_TRANSITO'
             when 'ENC000000012' then 'ENTREGADA'
           end as target_status
    from shipments s
    join routes r on r.id=s.route_id
    join agencies ao on ao.id=r.origin_agency_id
    join agencies ad on ad.id=r.destination_agency_id
    where s.code between 'ENC000000003' and 'ENC000000012'
  loop
    origin_id := guide.origin_agency_id;
    destination_id := guide.destination_agency_id;
    if not exists (select 1 from shipment_events where shipment_id=guide.id and event_type='RECIBIDA') then
      insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
      values (guide.id, origin_id, agent_id, 'RECIBIDA', 'Recepción validada y bulto etiquetado', guide.created_at);
    end if;
    if guide.target_status in ('ASIGNADA','EN_TRANSITO','DISPONIBLE','PENDIENTE_CONCILIACION','ENTREGADA')
      and not exists (select 1 from shipment_events where shipment_id=guide.id and event_type='ASIGNADA') then
      insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
      values (guide.id, origin_id, agent_id, 'ASIGNADA', 'Guía asignada al despacho programado', guide.created_at + interval '35 minutes');
    end if;
    if guide.target_status in ('EN_TRANSITO','DISPONIBLE','PENDIENTE_CONCILIACION','ENTREGADA')
      and not exists (select 1 from shipment_events where shipment_id=guide.id and event_type='EN_TRANSITO') then
      insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
      values (guide.id, origin_id, agent_id, 'EN_TRANSITO', 'Manifiesto cerrado y salida confirmada', guide.created_at + interval '1 hour');
    end if;
    if guide.target_status in ('DISPONIBLE','ENTREGADA')
      and not exists (select 1 from shipment_events where shipment_id=guide.id and event_type='DISPONIBLE') then
      insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
      values (guide.id, destination_id, agent_id, 'DISPONIBLE', 'Arribo conciliado; encomienda disponible para retiro', guide.created_at + interval '9 hours');
    end if;
    if guide.target_status='PENDIENTE_CONCILIACION'
      and not exists (select 1 from shipment_events where shipment_id=guide.id and event_type='PENDIENTE_CONCILIACION') then
      insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
      values (guide.id, origin_id, agent_id, 'PENDIENTE_CONCILIACION', 'Saldo pendiente identificado antes de habilitar la entrega', guide.created_at + interval '3 hours');
    end if;
  end loop;
end $$;

-- La entrega debe ocurrir cuando la guía está DISPONIBLE; luego se registra el último hito.
insert into deliveries(shipment_id, receiver_name, receiver_document, proof_reference, verified_by, delivered_at)
select s.id, 'Diego Valencia', 'SIM-1016', 'ENT-ENC000000012', u.id, s.created_at + interval '10 hours'
from shipments s cross join (select id from app_users where login='agente.lp') u
where s.code='ENC000000012'
  and not exists (select 1 from deliveries d where d.shipment_id=s.id);

insert into shipment_events(shipment_id, agency_id, user_id, event_type, note, occurred_at)
select s.id, ad.id, u.id, 'ENTREGADA', 'Identidad verificada y constancia de entrega registrada', s.created_at + interval '10 hours 5 minutes'
from shipments s
join routes r on r.id=s.route_id
join agencies ad on ad.id=r.destination_agency_id
cross join (select id from app_users where login='agente.lp') u
where s.code='ENC000000012'
  and not exists (select 1 from shipment_events e where e.shipment_id=s.id and e.event_type='ENTREGADA');

insert into incidents(shipment_id, type, description, status, blocks_delivery, responsible_id, evidence_url)
select s.id, 'SALDO_PENDIENTE', 'Cobro en destino pendiente de conciliación operativa.', 'EN_REVISION', true,
       (select id from app_users where login='agente.lp'), 'registro-interno/ENC000000007'
from shipments s where s.code='ENC000000007'
  and not exists (select 1 from incidents i where i.shipment_id=s.id and i.type='SALDO_PENDIENTE');

insert into incidents(shipment_id, type, description, status, blocks_delivery, responsible_id, evidence_url)
select s.id, 'EMPAQUE', 'Observación preventiva de embalaje; no bloquea la entrega.', 'ABIERTA', false,
       (select id from app_users where login='agente.lp'), 'registro-interno/ENC000000006'
from shipments s where s.code='ENC000000006'
  and not exists (select 1 from incidents i where i.shipment_id=s.id and i.type='EMPAQUE');

insert into trips(route_id, scheduled_departure, license_plate, carrier, status)
select r.id, now() - interval '5 hours', '3684-RKT', 'Transporte Andino', 'DESPACHADO'
from routes r join agencies o on o.id=r.origin_agency_id join agencies d on d.id=r.destination_agency_id
where o.city='La Paz' and d.city='Cochabamba'
  and not exists (select 1 from trips where license_plate='3684-RKT');

insert into manifests(trip_id, status, dispatched_at)
select t.id, 'CERRADO', t.scheduled_departure
from trips t where t.license_plate='3684-RKT'
  and not exists (select 1 from manifests m where m.trip_id=t.id);

insert into manifest_items(manifest_id, shipment_id, expected_packages, received_packages)
select m.id, s.id, 1, null
from manifests m join trips t on t.id=m.trip_id
join shipments s on s.code in ('ENC000000004','ENC000000006')
where t.license_plate='3684-RKT'
  and not exists (select 1 from manifest_items mi where mi.shipment_id=s.id);

select setval('shipment_code_seq', greatest(
  (select coalesce(max(substring(code from 4)::bigint), 1) from shipments where code ~ '^ENC[0-9]+$'),
  1
));
