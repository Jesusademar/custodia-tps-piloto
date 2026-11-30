-- TPS de encomiendas interdepartamentales
-- Ejecute este archivo en Query Tool de pgAdmin dentro de la base tps_encomiendas.

create extension if not exists pgcrypto;

create table if not exists agencies (
  id bigserial primary key,
  name varchar(90) not null,
  department varchar(50) not null,
  city varchar(50) not null unique,
  active boolean not null default true
);

create table if not exists app_users (
  id bigserial primary key,
  full_name varchar(120) not null,
  login varchar(60) not null unique,
  role varchar(30) not null check (role in ('AGENTE','CAJERO','OPERACIONES','ADMIN','JEFATURA')),
  agency_id bigint references agencies(id),
  password_hash text not null default 'CAMBIAR_EN_PRODUCCION',
  active boolean not null default true
);

create table if not exists customers (
  id bigserial primary key,
  full_name varchar(120) not null,
  document varchar(40) not null unique,
  phone varchar(30),
  created_at timestamptz not null default now()
);

create table if not exists routes (
  id bigserial primary key,
  origin_agency_id bigint not null references agencies(id),
  destination_agency_id bigint not null references agencies(id),
  estimated_hours numeric(5,2) not null default 12,
  active boolean not null default true,
  unique (origin_agency_id, destination_agency_id),
  check (origin_agency_id <> destination_agency_id)
);

create table if not exists tariffs (
  id bigserial primary key,
  route_id bigint not null references routes(id),
  valid_from date not null default current_date,
  valid_to date,
  base_amount numeric(10,2) not null check (base_amount >= 0),
  included_kg numeric(6,2) not null default 5,
  additional_kg_amount numeric(10,2) not null default 2,
  active boolean not null default true,
  check (valid_to is null or valid_to >= valid_from)
);

create sequence if not exists shipment_code_seq start 1;
create table if not exists shipments (
  id bigserial primary key,
  code varchar(20) not null unique default ('ENC' || lpad(nextval('shipment_code_seq')::text, 9, '0')),
  created_at timestamptz not null default now(),
  sender_id bigint not null references customers(id),
  recipient_id bigint not null references customers(id),
  route_id bigint not null references routes(id),
  tariff_id bigint references tariffs(id),
  fee numeric(10,2) not null check (fee >= 0),
  payment_mode varchar(20) not null default 'ORIGEN' check (payment_mode in ('ORIGEN','DESTINO')),
  status varchar(30) not null default 'RECIBIDA' check (status in ('RECIBIDA','ASIGNADA','EN_TRANSITO','PENDIENTE_CONCILIACION','DISPONIBLE','ENTREGADA','ANULADA')),
  operation_key uuid not null default gen_random_uuid(),
  check (sender_id <> recipient_id)
);

create table if not exists packages (
  id bigserial primary key,
  shipment_id bigint not null references shipments(id) on delete cascade,
  ordinal smallint not null default 1,
  description varchar(200) not null,
  weight_kg numeric(6,2) not null check (weight_kg > 0 and weight_kg <= 30),
  billable_weight_kg numeric(6,2) not null check (billable_weight_kg > 0 and billable_weight_kg <= 30),
  unique (shipment_id, ordinal)
);

create table if not exists payments (
  id bigserial primary key,
  shipment_id bigint not null references shipments(id),
  amount numeric(10,2) not null check (amount > 0),
  method varchar(30) not null default 'EFECTIVO',
  reference varchar(80) unique,
  created_at timestamptz not null default now(),
  user_id bigint references app_users(id)
);

create table if not exists trips (
  id bigserial primary key,
  route_id bigint not null references routes(id),
  scheduled_departure timestamptz,
  license_plate varchar(20),
  carrier varchar(120),
  status varchar(20) not null default 'ABIERTO' check (status in ('ABIERTO','DESPACHADO','ARRIBADO','CERRADO'))
);

create table if not exists manifests (
  id bigserial primary key,
  trip_id bigint not null unique references trips(id),
  status varchar(20) not null default 'ABIERTO' check (status in ('ABIERTO','CERRADO','ARRIBADO')),
  dispatched_at timestamptz,
  arrived_at timestamptz
);

create table if not exists manifest_items (
  manifest_id bigint not null references manifests(id) on delete cascade,
  shipment_id bigint not null unique references shipments(id),
  expected_packages smallint not null check (expected_packages > 0),
  received_packages smallint check (received_packages >= 0),
  primary key (manifest_id, shipment_id)
);

create table if not exists shipment_events (
  id bigserial primary key,
  shipment_id bigint not null references shipments(id) on delete cascade,
  agency_id bigint references agencies(id),
  user_id bigint references app_users(id),
  event_type varchar(30) not null,
  note varchar(300),
  occurred_at timestamptz not null default now()
);

create table if not exists incidents (
  id bigserial primary key,
  shipment_id bigint not null references shipments(id),
  type varchar(40) not null,
  description text not null,
  status varchar(20) not null default 'ABIERTA' check (status in ('ABIERTA','EN_REVISION','CERRADA')),
  blocks_delivery boolean not null default false,
  responsible_id bigint references app_users(id),
  evidence_url text,
  resolution text
);

create table if not exists deliveries (
  id bigserial primary key,
  shipment_id bigint not null unique references shipments(id),
  receiver_name varchar(120) not null,
  receiver_document varchar(40) not null,
  authorization_reference varchar(120),
  proof_reference varchar(120) not null,
  verified_by bigint references app_users(id),
  delivered_at timestamptz not null default now()
);

create table if not exists audit_log (
  id bigserial primary key,
  user_id bigint references app_users(id),
  entity varchar(60) not null,
  entity_id varchar(60) not null,
  action varchar(40) not null,
  detail jsonb,
  occurred_at timestamptz not null default now()
);

create or replace function shipment_balance(p_shipment_id bigint) returns numeric
language sql stable as $$
  select s.fee - coalesce(sum(p.amount), 0)
  from shipments s left join payments p on p.shipment_id = s.id
  where s.id = p_shipment_id
  group by s.fee
$$;

create or replace function sync_shipment_status() returns trigger language plpgsql as $$
begin
  if new.event_type in ('RECIBIDA','ASIGNADA','EN_TRANSITO','PENDIENTE_CONCILIACION','DISPONIBLE','ENTREGADA','ANULADA') then
    update shipments set status = new.event_type where id = new.shipment_id;
  end if;
  return new;
end $$;
drop trigger if exists shipment_status_from_event on shipment_events;
create trigger shipment_status_from_event after insert on shipment_events for each row execute function sync_shipment_status();

create or replace function validate_delivery() returns trigger language plpgsql as $$
declare current_status varchar(30); outstanding numeric; blocked boolean;
begin
  select status, shipment_balance(id) into current_status, outstanding from shipments where id = new.shipment_id;
  select exists(select 1 from incidents where shipment_id = new.shipment_id and blocks_delivery and status <> 'CERRADA') into blocked;
  if current_status <> 'DISPONIBLE' then raise exception 'La guía debe estar DISPONIBLE para entregar'; end if;
  if outstanding > 0 then raise exception 'No se puede entregar una guía con saldo pendiente'; end if;
  if blocked then raise exception 'Una incidencia abierta bloquea la entrega'; end if;
  return new;
end $$;
drop trigger if exists delivery_preconditions on deliveries;
create trigger delivery_preconditions before insert on deliveries for each row execute function validate_delivery();

create or replace view v_shipment_tracking as
select s.id, s.code, s.status, s.created_at, s.fee, shipment_balance(s.id) as balance,
       ao.city as origin, ad.city as destination, sender.full_name as sender_name, recipient.full_name as recipient_name
from shipments s
join routes r on r.id=s.route_id
join agencies ao on ao.id=r.origin_agency_id
join agencies ad on ad.id=r.destination_agency_id
join customers sender on sender.id=s.sender_id
join customers recipient on recipient.id=s.recipient_id;

insert into agencies (name, department, city) values
  ('Agencia Central La Paz','La Paz','La Paz'),
  ('Agencia Cochabamba','Cochabamba','Cochabamba'),
  ('Agencia Santa Cruz','Santa Cruz','Santa Cruz')
on conflict (city) do nothing;

insert into routes (origin_agency_id,destination_agency_id,estimated_hours)
select o.id,d.id,12 from agencies o cross join agencies d
where o.city <> d.city and o.city in ('La Paz','Cochabamba','Santa Cruz') and d.city in ('La Paz','Cochabamba','Santa Cruz')
on conflict (origin_agency_id,destination_agency_id) do nothing;

insert into tariffs (route_id,base_amount,included_kg,additional_kg_amount)
select r.id,20,5,2 from routes r where not exists (select 1 from tariffs t where t.route_id=r.id and t.active);

insert into app_users (full_name,login,role,agency_id)
select 'Agente La Paz','agente.lp','AGENTE',id from agencies where city='La Paz'
on conflict (login) do nothing;

-- Datos iniciales para comprobar panel, consulta y reglas de entrega.
do $$
declare
  sender_id bigint;
  recipient_id bigint;
  route_record record;
  shipment_id bigint;
  agent_id bigint;
begin
  if not exists (select 1 from shipments where code = 'ENC000000001') then
    insert into customers(full_name, document, phone)
    values ('Remitente demostración', 'DEMO-001', '70000001')
    on conflict(document) do update set full_name=excluded.full_name
    returning id into sender_id;

    insert into customers(full_name, document, phone)
    values ('Destinatario demostración', 'DEMO-002', '70000002')
    on conflict(document) do update set full_name=excluded.full_name
    returning id into recipient_id;

    select r.id as route_id, r.origin_agency_id, t.id as tariff_id
    into route_record
    from routes r
    join agencies o on o.id=r.origin_agency_id
    join agencies d on d.id=r.destination_agency_id
    join tariffs t on t.route_id=r.id and t.active
    where o.city='La Paz' and d.city='Cochabamba'
    order by t.id limit 1;

    select id into agent_id from app_users where login='agente.lp';
    insert into shipments(code, sender_id, recipient_id, route_id, tariff_id, fee, status)
    values ('ENC000000001', sender_id, recipient_id, route_record.route_id, route_record.tariff_id, 27.00, 'RECIBIDA')
    returning id into shipment_id;

    insert into packages(shipment_id, description, weight_kg, billable_weight_kg)
    values (shipment_id, 'Paquete de demostración', 8.50, 8.50);
    insert into payments(shipment_id, amount, method, reference, user_id)
    values (shipment_id, 27.00, 'EFECTIVO', 'REC-ENC-000001', agent_id);
    insert into shipment_events(shipment_id, agency_id, user_id, event_type, note)
    values (shipment_id, route_record.origin_agency_id, agent_id, 'RECIBIDA', 'Guía inicial para comprobar el TPS');

    perform setval('shipment_code_seq', greatest((select coalesce(max(id),0) from shipments), 1));
  end if;
end $$;
