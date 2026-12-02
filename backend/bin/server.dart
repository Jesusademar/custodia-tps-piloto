import 'dart:convert';
import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

Map<String, String> get _env => Platform.environment;

Response jsonResponse(Object body, {int status = 200}) => Response(
      status,
      body: jsonEncode(body),
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> main() async {
  final dbPassword = _env['DB_PASSWORD'];
  if (dbPassword == null || dbPassword.isEmpty) {
    stderr.writeln(
      'Falta DB_PASSWORD. Defínala en la terminal antes de iniciar la API.',
    );
    exitCode = 64;
    return;
  }
  final connection = await Connection.open(
    Endpoint(
      host: _env['DB_HOST'] ?? 'localhost',
      port: int.tryParse(_env['DB_PORT'] ?? '') ?? 5432,
      database: _env['DB_NAME'] ?? 'tps_encomiendas',
      username: _env['DB_USER'] ?? 'postgres',
      password: dbPassword,
    ),
    settings: const ConnectionSettings(sslMode: SslMode.disable),
  );

  final router = Router()
    ..get('/api/health', (_) async => jsonResponse({'ok': true}))
    ..get('/api/dashboard', (_) => dashboard(connection))
    ..get('/api/quote', (Request request) => quote(connection, request))
    ..get('/api/shipments/<code>',
        (Request _, String code) => shipment(connection, code))
    ..post('/api/shipments',
        (Request request) => createShipment(connection, request));

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(_cors())
      .addHandler(router.call);
  final server = await io.serve(handler, InternetAddress.anyIPv4,
      int.tryParse(_env['API_PORT'] ?? '') ?? 8080);
  stdout.writeln(
      'API TPS disponible en http://${server.address.host}:${server.port}');
}

Middleware _cors() => (Handler inner) => (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: _corsHeaders);
      }
      final response = await inner(request);
      return response.change(headers: _corsHeaders);
    };
const _corsHeaders = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, OPTIONS',
  'access-control-allow-headers': 'content-type'
};

Map<String, dynamic> rowToMap(ResultRow row) => row.toColumnMap();

num toNumber(Object? value) => value is num ? value : num.parse('$value');

Future<Response> dashboard(Connection db) async {
  try {
    final counts = await db.execute(Sql.named('''
      select count(*) filter(where status='RECIBIDA') as received,
             count(*) filter(where status='EN_TRANSITO') as in_transit,
             count(*) filter(where status='DISPONIBLE') as available,
             count(*) filter(where status='PENDIENTE_CONCILIACION') as incidents,
             count(*) filter(where status='ENTREGADA') as delivered,
             count(*) filter(where status='ASIGNADA') as assigned
      from shipments'''));
    final operation = await db.execute(Sql.named('''
      select
        (select count(*) from trips where status in ('ABIERTO','DESPACHADO')) as active_trips,
        (select count(*) from manifests where status='CERRADO') as closed_manifests,
        (select count(*) from incidents where status <> 'CERRADA') as open_incidents,
        (select count(*) from v_shipment_tracking where balance > 0) as pending_balances'''));
    final recent = await db.execute(Sql.named('''
      select code, origin || ' → ' || destination as route, status
      from v_shipment_tracking order by created_at desc limit 8'''));
    final c = counts.isEmpty ? <String, dynamic>{} : rowToMap(counts.first);
    final o =
        operation.isEmpty ? <String, dynamic>{} : rowToMap(operation.first);
    return jsonResponse({
      'received': toNumber(c['received'] ?? 0).toInt(),
      'inTransit': toNumber(c['in_transit'] ?? 0).toInt(),
      'available': toNumber(c['available'] ?? 0).toInt(),
      'incidents': toNumber(c['incidents'] ?? 0).toInt(),
      'delivered': toNumber(c['delivered'] ?? 0).toInt(),
      'assigned': toNumber(c['assigned'] ?? 0).toInt(),
      'activeTrips': toNumber(o['active_trips'] ?? 0).toInt(),
      'closedManifests': toNumber(o['closed_manifests'] ?? 0).toInt(),
      'openIncidents': toNumber(o['open_incidents'] ?? 0).toInt(),
      'pendingBalances': toNumber(o['pending_balances'] ?? 0).toInt(),
      'recent': recent.map(rowToMap).toList(),
    });
  } catch (e) {
    return jsonResponse({'error': '$e'}, status: 500);
  }
}

Future<Response> quote(Connection db, Request request) async {
  try {
    final origin = request.url.queryParameters['origin'];
    final destination = request.url.queryParameters['destination'];
    final kg = double.tryParse(request.url.queryParameters['weightKg'] ?? '');
    if (origin == null ||
        destination == null ||
        origin == destination ||
        kg == null ||
        kg <= 0 ||
        kg > 30) {
      return jsonResponse({'error': 'Ruta o peso inválido para el piloto'},
          status: 400);
    }
    final rows = await db.execute(Sql.named('''
      select t.id, t.base_amount, t.included_kg, t.additional_kg_amount,
             o.city as origin, d.city as destination
      from routes r
      join agencies o on o.id=r.origin_agency_id
      join agencies d on d.id=r.destination_agency_id
      join tariffs t on t.route_id=r.id and t.active
        and t.valid_from<=current_date
        and (t.valid_to is null or t.valid_to>=current_date)
      where o.city=@origin and d.city=@destination and r.active
      order by t.id desc limit 1'''), parameters: {
      'origin': origin,
      'destination': destination,
    });
    if (rows.isEmpty) {
      return jsonResponse({'error': 'No hay tarifa vigente para esta ruta'},
          status: 404);
    }
    final tariff = rowToMap(rows.first);
    final base = toNumber(tariff['base_amount']).toDouble();
    final included = toNumber(tariff['included_kg']).toDouble();
    final additional = toNumber(tariff['additional_kg_amount']).toDouble();
    final extraKg = (kg - included).clamp(0, double.infinity);
    return jsonResponse({
      'tariffId': tariff['id'],
      'route': '${tariff['origin']} → ${tariff['destination']}',
      'baseAmount': base,
      'includedKg': included,
      'additionalKgAmount': additional,
      'extraKg': extraKg,
      'fee': base + extraKg * additional,
    });
  } catch (e) {
    return jsonResponse({'error': '$e'}, status: 500);
  }
}

Future<Response> shipment(Connection db, String code) async {
  try {
    final rows = await db.execute(Sql.named('''
          select v.id, v.code, v.status, v.origin, v.destination, v.fee, v.balance,
                 v.sender_name, v.recipient_name, s.payment_mode,
                 to_char(s.created_at, 'DD/MM/YYYY HH24:MI') as created_at,
                 coalesce(p.description, 'Sin descripción') as package_description,
                 coalesce(p.weight_kg, 0) as weight_kg
          from v_shipment_tracking v
          join shipments s on s.id=v.id
          left join lateral (
            select description, weight_kg from packages
            where shipment_id=s.id order by ordinal limit 1
          ) p on true
          where v.code=@code'''), parameters: {'code': code});
    if (rows.isEmpty)
      return jsonResponse({'error': 'Guía no encontrada'}, status: 404);
    final item = rowToMap(rows.first);
    final events = await db.execute(Sql.named('''
      select e.event_type as type, to_char(e.occurred_at, 'YYYY-MM-DD HH24:MI') as at, coalesce(a.city,'Sin agencia') as agency
      from shipment_events e left join agencies a on a.id=e.agency_id
      where e.shipment_id=@id order by e.occurred_at'''),
        parameters: {'id': item['id']});
    return jsonResponse({
      'code': item['code'],
      'status': item['status'],
      'route': '${item['origin']} → ${item['destination']}',
      'fee': toNumber(item['fee']).toDouble(),
      'balance': toNumber(item['balance']).toDouble(),
      'senderName': item['sender_name'],
      'recipientName': item['recipient_name'],
      'paymentMode': item['payment_mode'],
      'createdAt': item['created_at'],
      'packageDescription': item['package_description'],
      'weightKg': toNumber(item['weight_kg']).toDouble(),
      'events': events.map(rowToMap).toList(),
    });
  } catch (e) {
    return jsonResponse({'error': '$e'}, status: 500);
  }
}

Future<Response> createShipment(Connection db, Request request) async {
  try {
    final payload =
        jsonDecode(await request.readAsString()) as Map<String, dynamic>;
    final origin = payload['origin']?.toString();
    final destination = payload['destination']?.toString();
    final sender = payload['sender'] as Map<String, dynamic>?;
    final recipient = payload['recipient'] as Map<String, dynamic>?;
    final package = payload['package'] as Map<String, dynamic>?;
    final paymentMode = payload['paymentMode']?.toString() ?? 'DESTINO';
    final kg = (package?['weightKg'] as num?)?.toDouble();
    if (origin == null ||
        destination == null ||
        origin == destination ||
        sender == null ||
        recipient == null ||
        package == null ||
        !const ['ORIGEN', 'DESTINO'].contains(paymentMode) ||
        kg == null ||
        kg <= 0 ||
        kg > 30) {
      return jsonResponse({'error': 'Datos de recepción inválidos'},
          status: 400);
    }
    final result = await db.runTx((tx) async {
      final routeRows = await tx.execute(Sql.named('''
        select r.id, r.origin_agency_id, t.id as tariff_id, t.base_amount, t.included_kg, t.additional_kg_amount
        from routes r join agencies o on o.id=r.origin_agency_id join agencies d on d.id=r.destination_agency_id
        join tariffs t on t.route_id=r.id and t.active and t.valid_from<=current_date and (t.valid_to is null or t.valid_to>=current_date)
        where o.city=@origin and d.city=@destination and r.active limit 1'''),
          parameters: {'origin': origin, 'destination': destination});
      if (routeRows.isEmpty)
        throw StateError(
            'No existe una ruta y tarifa vigente para esta combinación');
      final route = rowToMap(routeRows.first);
      Future<int> upsertCustomer(Map<String, dynamic> value) async {
        final r = await tx.execute(Sql.named('''
          insert into customers(full_name,document) values(@name,@document)
          on conflict(document) do update set full_name=excluded.full_name
          returning id'''), parameters: {
          'name': value['name'].toString(),
          'document': value['document'].toString()
        });
        return rowToMap(r.first)['id'] as int;
      }

      final senderId = await upsertCustomer(sender);
      final recipientId = await upsertCustomer(recipient);
      final fee = toNumber(route['base_amount']).toDouble() +
          (kg - toNumber(route['included_kg']).toDouble())
                  .clamp(0, double.infinity) *
              toNumber(route['additional_kg_amount']).toDouble();
      final inserted = await tx.execute(Sql.named('''
        insert into shipments(sender_id,recipient_id,route_id,tariff_id,fee,payment_mode)
        values(@sender,@recipient,@route,@tariff,@fee,@paymentMode) returning id,code'''),
          parameters: {
            'sender': senderId,
            'recipient': recipientId,
            'route': route['id'],
            'tariff': route['tariff_id'],
            'fee': fee,
            'paymentMode': paymentMode,
          });
      final shipment = rowToMap(inserted.first);
      await tx.execute(
          Sql.named(
              '''insert into packages(shipment_id,description,weight_kg,billable_weight_kg) values(@id,@description,@kg,@kg)'''),
          parameters: {
            'id': shipment['id'],
            'description': package['description'].toString(),
            'kg': kg
          });
      if (paymentMode == 'ORIGEN') {
        await tx.execute(
          Sql.named('''
            insert into payments(shipment_id,amount,method,reference)
            values(@shipment,@amount,'EFECTIVO',@reference)'''),
          parameters: {
            'shipment': shipment['id'],
            'amount': fee,
            'reference': 'REC-${shipment['code']}',
          },
        );
      }
      await tx.execute(
          Sql.named(
              '''insert into shipment_events(shipment_id,agency_id,event_type,note) values(@id,@agency,'RECIBIDA','Guía creada desde la recepción web')'''),
          parameters: {
            'id': shipment['id'],
            'agency': route['origin_agency_id']
          });
      return {
        'code': shipment['code'],
        'fee': fee,
        'paymentMode': paymentMode,
        'balance': paymentMode == 'ORIGEN' ? 0 : fee,
      };
    });
    return jsonResponse(result, status: 201);
  } catch (e) {
    return jsonResponse({'error': '$e'}, status: 400);
  }
}
