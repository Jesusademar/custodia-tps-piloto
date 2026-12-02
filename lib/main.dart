import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const navy = Color(0xFF0B1F3A);
const blue = Color(0xFF123554);
const aqua = Color(0xFF58D1C3);
const yellow = Color(0xFFF5DD4B);
const paper = Color(0xFFF6F3EA);
const muted = Color(0xFF9EB3C7);

void main() => runApp(const CustodiaApp());

class CustodiaApp extends StatelessWidget {
  const CustodiaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Custodia TPS',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(
        seedColor: aqua,
        brightness: Brightness.dark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0A223E),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        labelStyle: const TextStyle(color: muted),
        floatingLabelStyle: const TextStyle(color: aqua),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF36536E)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF36536E)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: aqua, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        side: const BorderSide(color: Color(0xFF36536E)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    ),
    home: const Shell(),
  );
}

class Api {
  Api({String? url})
    : url =
          url ??
          const String.fromEnvironment(
            'API_URL',
            defaultValue: 'http://localhost:8080/api',
          );
  final String url;

  /// GitHub Pages solo sirve la interfaz estática: no puede alcanzar el
  /// PostgreSQL que se ejecuta en la computadora de quien presenta.
  bool get isPublicDemo => Uri.base.host.endsWith('github.io');
  Future<Map<String, dynamic>> getDashboard() async {
    final r = await http
        .get(Uri.parse('$url/dashboard'))
        .timeout(const Duration(seconds: 3));
    if (r.statusCode != 200) throw Exception('No se pudo leer el panel');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> track(String code) async {
    final r = await http
        .get(Uri.parse('$url/shipments/$code'))
        .timeout(const Duration(seconds: 3));
    if (r.statusCode != 200) throw Exception('Guía no encontrada');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final r = await http
        .post(
          Uri.parse('$url/shipments'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 3));
    if (r.statusCode != 201) {
      throw Exception(
        (jsonDecode(r.body) as Map)['error'] ??
            'No fue posible registrar la guía',
      );
    }
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> quote({
    required String origin,
    required String destination,
    required double weightKg,
  }) async {
    final uri = Uri.parse('$url/quote').replace(
      queryParameters: {
        'origin': origin,
        'destination': destination,
        'weightKg': '$weightKg',
      },
    );
    final r = await http.get(uri).timeout(const Duration(seconds: 3));
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) {
      throw Exception(body['error'] ?? 'No se pudo calcular la tarifa');
    }
    return body;
  }
}

/// Datos locales para una demostración navegable aun cuando la API no esté
/// iniciada. La API reemplaza estos datos automáticamente al conectarse.
class DemoStore {
  static int _next = 4;
  static final List<Map<String, dynamic>> _shipments = [
    {
      'code': 'ENC000000001',
      'route': 'La Paz → Cochabamba',
      'status': 'EN_TRANSITO',
      'balance': 0.0,
      'paymentMode': 'ORIGEN',
      'events': [
        {'type': 'RECIBIDA', 'at': '25 nov · 09:10', 'agency': 'La Paz'},
        {'type': 'ASIGNADA', 'at': '25 nov · 09:35', 'agency': 'La Paz'},
        {'type': 'EN_TRANSITO', 'at': '25 nov · 10:15', 'agency': 'La Paz'},
      ],
    },
    {
      'code': 'ENC000000002',
      'route': 'Cochabamba → Santa Cruz',
      'status': 'DISPONIBLE',
      'balance': 0.0,
      'paymentMode': 'ORIGEN',
      'events': [
        {'type': 'RECIBIDA', 'at': '25 nov · 08:20', 'agency': 'Cochabamba'},
        {'type': 'EN_TRANSITO', 'at': '25 nov · 08:50', 'agency': 'Cochabamba'},
        {'type': 'DISPONIBLE', 'at': '25 nov · 12:05', 'agency': 'Santa Cruz'},
      ],
    },
    {
      'code': 'ENC000000003',
      'route': 'Santa Cruz → La Paz',
      'status': 'RECIBIDA',
      'balance': 18.0,
      'paymentMode': 'DESTINO',
      'events': [
        {'type': 'RECIBIDA', 'at': '25 nov · 11:48', 'agency': 'Santa Cruz'},
      ],
    },
  ];

  static Map<String, dynamic> get dashboard => {
    'received': _shipments.where((s) => s['status'] == 'RECIBIDA').length,
    'inTransit': _shipments.where((s) => s['status'] == 'EN_TRANSITO').length,
    'available': _shipments.where((s) => s['status'] == 'DISPONIBLE').length,
    'incidents': 1,
    'delivered': 0,
    'assigned': 0,
    'activeTrips': 1,
    'closedManifests': 1,
    'openIncidents': 1,
    'pendingBalances': 1,
    'recent': _shipments.reversed
        .take(4)
        .map(
          (s) => {
            'code': s['code'],
            'route': s['route'],
            'status': s['status'],
          },
        )
        .toList(),
  };

  static Map<String, dynamic>? track(String code) {
    for (final shipment in _shipments) {
      if (shipment['code'].toString().toUpperCase() == code.toUpperCase()) {
        return shipment;
      }
    }
    return null;
  }

  static List<Map<String, dynamic>> get shipments =>
      List<Map<String, dynamic>>.unmodifiable(_shipments);

  static Map<String, dynamic>? setStatus(
    String code,
    String status, {
    String? agency,
    String? note,
  }) {
    final shipment = track(code);
    if (shipment == null) return null;
    shipment['status'] = status;
    (shipment['events'] as List).add({
      'type': status,
      'at': 'Ahora',
      'agency': agency ?? shipment['route'].toString().split(' → ').last,
      'note': ?note,
    });
    return shipment;
  }

  static Map<String, dynamic>? collect(String code) {
    final shipment = track(code);
    if (shipment == null) return null;
    shipment['balance'] = 0.0;
    shipment['paymentMode'] = 'EFECTIVO';
    (shipment['events'] as List).add({
      'type': 'COBRO_REGISTRADO',
      'at': 'Ahora',
      'agency': shipment['route'].toString().split(' → ').first,
    });
    return shipment;
  }

  /// Misma regla tarifaria vigente sembrada para el piloto: Bs 20 hasta
  /// 5 kg y Bs 2 por cada kg adicional. Así la demo pública no inventa un
  /// precio distinto al de la API local.
  static Map<String, dynamic> quote({
    required String origin,
    required String destination,
    required double weightKg,
  }) {
    const base = 20.0;
    const included = 5.0;
    const additional = 2.0;
    final extra = (weightKg - included).clamp(0.0, double.infinity);
    return {
      'tariffId': 'DEMO-VIGENTE',
      'route': '$origin → $destination',
      'baseAmount': base,
      'includedKg': included,
      'additionalKgAmount': additional,
      'extraKg': extra,
      'fee': base + extra * additional,
    };
  }

  static Map<String, dynamic> create(Map<String, dynamic> request) {
    final code = 'ENC${_next.toString().padLeft(9, '0')}';
    _next++;
    final shipment = <String, dynamic>{
      'code': code,
      'route': '${request['origin']} → ${request['destination']}',
      'status': 'RECIBIDA',
      'balance': request['paymentMode'] == 'ORIGEN'
          ? 0.0
          : request['fee'] ?? 0.0,
      'senderName': (request['sender'] as Map?)?['name'],
      'recipientName': (request['recipient'] as Map?)?['name'],
      'packageDescription': (request['package'] as Map?)?['description'],
      'weightKg': (request['package'] as Map?)?['weightKg'],
      'fee': request['fee'] ?? 0.0,
      'paymentMode': request['paymentMode'] ?? 'DESTINO',
      'createdAt': 'Ahora',
      'events': [
        {'type': 'RECIBIDA', 'at': 'Ahora', 'agency': request['origin']},
        if (request['paymentMode'] == 'ORIGEN')
          {
            'type': 'COBRO_ORIGEN_CONFIRMADO',
            'at': 'Ahora',
            'agency': request['origin'],
          }
        else
          {
            'type': 'SALDO_PENDIENTE_DESTINO',
            'at': 'Ahora',
            'agency': request['origin'],
          },
      ],
    };
    _shipments.add(shipment);
    return {'code': code, 'fee': request['fee'] ?? 0.0};
  }

  static Map<String, dynamic>? advance(String code) {
    final shipment = track(code);
    if (shipment == null) return null;
    const next = {
      'RECIBIDA': 'ASIGNADA',
      'ASIGNADA': 'EN_TRANSITO',
      'EN_TRANSITO': 'DISPONIBLE',
      'DISPONIBLE': 'ENTREGADA',
    };
    final newStatus = next[shipment['status']];
    if (newStatus == null) return shipment;
    shipment['status'] = newStatus;
    (shipment['events'] as List).add({
      'type': newStatus,
      'at': 'Ahora',
      'agency': newStatus == 'DISPONIBLE' || newStatus == 'ENTREGADA'
          ? shipment['route'].toString().split(' → ').last
          : shipment['route'].toString().split(' → ').first,
    });
    return shipment;
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final api = Api();
  int page = 0;
  bool loading = true;
  bool online = false;
  String? notice;
  String trackCode = 'ENC000000001';
  Map<String, dynamic> data = DemoStore.dashboard;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    setState(() {
      loading = true;
      notice = null;
    });
    try {
      data = await api.getDashboard();
      online = true;
    } catch (_) {
      online = false;
      data = DemoStore.dashboard;
      notice = 'Modo presentación activo: puedes crear guías, rastrearlas y avanzar su custodia localmente. Conecta PostgreSQL para datos reales.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      Dashboard(
        data: data,
        loading: loading,
        online: online,
        notice: notice,
        onRefresh: refresh,
        onNew: () => setState(() => page = 1),
        onTrack: () => setState(() => page = 2),
        onTrackCode: (code) => setState(() {
          trackCode = code;
          page = 2;
        }),
      ),
      Register(api: api, onCreated: refresh),
      Track(key: ValueKey(trackCode), api: api, initialCode: trackCode),
      Operations(onChanged: refresh),
      const Management(),
      const Access(),
      const Scope(),
    ];
    return Scaffold(
      body: Stack(
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF174B70), navy, Color(0xFF071426)],
              ),
            ),
            child: SizedBox.expand(),
          ),
          Positioned(
            top: -190,
            right: -120,
            child: _AmbientGlow(color: aqua.withValues(alpha: .13), size: 440),
          ),
          Positioned(
            bottom: -240,
            left: 120,
            child: _AmbientGlow(
              color: yellow.withValues(alpha: .06),
              size: 470,
            ),
          ),
          SafeArea(
            child: Row(
              children: [
                Sidebar(selected: page, onTap: (v) => setState(() => page = v)),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(page),
                      child: screens[page],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 120, spreadRadius: 70)],
      ),
    ),
  );
}

class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.selected, required this.onTap});
  final int selected;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.of(context).size.width < 820;
    final items = [
      (Icons.space_dashboard_outlined, 'Panel'),
      (Icons.add_box_outlined, 'Nueva guía'),
      (Icons.travel_explore_outlined, 'Rastrear'),
      (Icons.local_shipping_outlined, 'Operación'),
      (Icons.tune_outlined, 'Gestión'),
      (Icons.lock_open_outlined, 'Acceso'),
      (Icons.rule_outlined, 'Alcance'),
    ];
    return Container(
      width: compact ? 72 : 230,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF091D36), Color(0xFF061426)],
        ),
        border: Border(right: BorderSide(color: Color(0xFF28435F))),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 18,
        vertical: 22,
      ),
      child: Column(
        crossAxisAlignment: compact
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          const Icon(Icons.inventory_2_outlined, color: yellow, size: 30),
          if (!compact) ...[
            const SizedBox(height: 12),
            const Text(
              'CUSTODIA',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const Text(
              'TPS PILOTO',
              style: TextStyle(
                color: aqua,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ],
          const SizedBox(height: 38),
          for (var i = 0; i < items.length; i++) ...[
            _Nav(
              icon: items[i].$1,
              label: items[i].$2,
              active: selected == i,
              compact: compact,
              onTap: () => onTap(i),
            ),
            const SizedBox(height: 8),
          ],
          const Spacer(),
          if (!compact)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: blue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PILOTO ACADÉMICO',
                    style: TextStyle(
                      color: aqua,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'La Paz\nCochabamba\nSanta Cruz',
                    style: TextStyle(fontWeight: FontWeight.bold, height: 1.35),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Nav extends StatelessWidget {
  const _Nav({
    required this.icon,
    required this.label,
    required this.active,
    required this.compact,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active, compact;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 13 : 14,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: active ? blue : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: active ? yellow : muted),
          if (!compact) ...[
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : muted,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class Frame extends StatelessWidget {
  const Frame({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    this.action,
    this.caseId,
  });
  final String eyebrow, title, subtitle;
  final Widget child;
  final Widget? action;
  final String? caseId;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        box.maxWidth < 720 ? 24 : 52,
        34,
        box.maxWidth < 720 ? 24 : 52,
        48,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    eyebrow.toUpperCase(),
                    style: const TextStyle(
                      color: aqua,
                      fontSize: 12,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (caseId != null) CaseWatermark(label: caseId!),
                if (caseId != null)
                  IconButton(
                    tooltip: 'Ver procedimiento del caso de uso',
                    onPressed: () => ProcedureSheet.show(context, caseId!),
                    icon: const Icon(Icons.menu_book_outlined, color: aqua),
                  ),
                if (caseId != null && action != null) const SizedBox(width: 8),
                ?action,
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: box.maxWidth < 720 ? 30 : 42,
                height: 1.05,
                fontWeight: FontWeight.w800,
                color: paper,
              ),
            ),
            const SizedBox(height: 13),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 17, height: 1.4, color: muted),
            ),
            const SizedBox(height: 20),
            Container(width: 82, height: 4, color: yellow),
            const SizedBox(height: 34),
            child,
          ],
        ),
      ),
    ),
  );
}

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.data,
    required this.loading,
    required this.online,
    required this.notice,
    required this.onRefresh,
    required this.onNew,
    required this.onTrack,
    required this.onTrackCode,
  });
  final Map<String, dynamic> data;
  final bool loading, online;
  final String? notice;
  final VoidCallback onRefresh, onNew, onTrack;
  final ValueChanged<String> onTrackCode;
  int c(String key) => (data[key] as num?)?.toInt() ?? 0;
  @override
  Widget build(BuildContext context) => Frame(
    eyebrow: online ? 'Operación conectada' : 'Vista de demostración',
    title: 'Control de custodia\nen una sola guía',
    subtitle: 'Seguimiento operativo para el piloto de encomiendas interdepartamentales.',
    caseId: 'CU-10 · Reporte operativo',
    action: IconButton(
      onPressed: onRefresh,
      icon: const Icon(Icons.refresh, color: aqua),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notice != null) Notice(text: notice!, color: yellow),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: LinearProgressIndicator(color: aqua, backgroundColor: blue),
          ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: onNew,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Nueva guía'),
              style: FilledButton.styleFrom(
                backgroundColor: yellow,
                foregroundColor: navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: onTrack,
              icon: const Icon(Icons.travel_explore),
              label: Text(online ? 'Rastrear guía' : 'Rastrear demo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: aqua,
                side: const BorderSide(color: aqua),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.sync),
              label: const Text('Actualizar panel'),
              style: OutlinedButton.styleFrom(
                foregroundColor: paper,
                side: const BorderSide(color: Color(0xFF36536E)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const PresentationDialog(),
              ),
              icon: const Icon(Icons.present_to_all_outlined),
              label: const Text('Guion de exposición'),
              style: OutlinedButton.styleFrom(
                foregroundColor: yellow,
                side: BorderSide(color: yellow.withValues(alpha: .65)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            Metric(
              value: c('received'),
              label: 'RECIBIDAS',
              detail: 'Pendientes de despacho',
              color: yellow,
            ),
            Metric(
              value: c('inTransit'),
              label: 'EN TRÁNSITO',
              detail: 'Con manifiesto cerrado',
              color: aqua,
            ),
            Metric(
              value: c('available'),
              label: 'DISPONIBLES',
              detail: 'Listas para retirar',
              color: const Color(0xFF8ED6F4),
            ),
            Metric(
              value: c('incidents'),
              label: 'INCIDENCIAS',
              detail: 'Abiertas o en revisión',
              color: const Color(0xFFF29279),
            ),
            Metric(
              value: c('delivered'),
              label: 'ENTREGADAS',
              detail: 'Con constancia registrada',
              color: const Color(0xFFB6B3F7),
            ),
            Metric(
              value: c('assigned'),
              label: 'ASIGNADAS',
              detail: 'Preparadas para despacho',
              color: const Color(0xFFF0A85A),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const StatusStrip(),
        const SizedBox(height: 18),
        OperationPulse(data: data),
        const SizedBox(height: 32),
        LayoutBuilder(
          builder: (context, b) {
            final recent = (data['recent'] as List?)?.cast<Map>() ?? const [];
            final left = Recent(recent: recent, onSelect: onTrackCode);
            final right = Process(onNew: onNew);
            return b.maxWidth < 830
                ? Column(children: [left, const SizedBox(height: 18), right])
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: 18),
                      Expanded(flex: 2, child: right),
                    ],
                  );
          },
        ),
      ],
    ),
  );
}

class PresentationDialog extends StatelessWidget {
  const PresentationDialog({super.key});

  @override
  Widget build(BuildContext c) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(22),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860, maxHeight: 760),
      child: Container(
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF174363), navy],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: aqua.withValues(alpha: .55)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 34,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: yellow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.school_outlined, color: navy),
                ),
                const SizedBox(width: 13),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Guion para exponer el TPS',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Proyecto de encomiendas interdepartamentales',
                        style: TextStyle(color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Notice(
              text: 'Idea central: una sola guía conserva la trazabilidad desde recepción hasta entrega, con cobro, manifiesto, arribo, incidencias y reporte.',
              color: yellow,
            ),
            const SizedBox(height: 18),
            const Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    PresentationPoint(
                      n: '01',
                      title: 'Contexto y actores',
                      body: 'Presenta el piloto entre La Paz, Cochabamba y Santa Cruz. Explica los roles: agente, cajero, operaciones, jefatura y administrador.',
                      caseId: 'CU-11',
                    ),
                    PresentationPoint(
                      n: '02',
                      title: 'Recepción y tarifa',
                      body: 'Registra remitente, destinatario, ruta y bulto. Calcula la tarifa vigente y elige si paga el remitente ahora o queda saldo para el destinatario.',
                      caseId: 'CU-01 · CU-02',
                    ),
                    PresentationPoint(
                      n: '03',
                      title: 'Caja y despacho',
                      body: 'Muestra el cobro con comprobante, luego el manifiesto: seleccionar guías recibidas, asignar, contar y cerrar salida.',
                      caseId: 'CU-03 · CU-04',
                    ),
                    PresentationPoint(
                      n: '04',
                      title: 'Arribo y entrega',
                      body: 'En destino se concilia el manifiesto. La entrega exige receptor acreditado y saldo en cero; el sistema emite constancia.',
                      caseId: 'CU-05 · CU-07',
                    ),
                    PresentationPoint(
                      n: '05',
                      title: 'Consulta e incidencias',
                      body: 'Rastrear enseña estado e historial cronológico. Si hay diferencia, abre una incidencia y protege la custodia.',
                      caseId: 'CU-06 · CU-08',
                    ),
                    PresentationPoint(
                      n: '06',
                      title: 'Control y cierre',
                      body: 'Administración versiona tarifas y deja auditoría. Reportes consolida operación, saldos e incidencias para jefatura.',
                      caseId: 'CU-09 · CU-10',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.tips_and_updates_outlined,
                  color: aqua,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Tip: abre cada pantalla y usa el checklist. Así demuestras cada paso sin saltarte el caso de uso.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Listo para presentar'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class PresentationPoint extends StatelessWidget {
  const PresentationPoint({
    super.key,
    required this.n,
    required this.title,
    required this.body,
    required this.caseId,
  });
  final String n, title, body, caseId;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 31,
          height: 31,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: aqua.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            n,
            style: const TextStyle(
              color: aqua,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    caseId,
                    style: const TextStyle(
                      color: yellow,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(body, style: const TextStyle(color: muted, height: 1.35)),
            ],
          ),
        ),
      ],
    ),
  );
}

class OperationPulse extends StatelessWidget {
  const OperationPulse({super.key, required this.data});
  final Map<String, dynamic> data;
  int c(String key) => (data[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.radar_outlined, color: aqua),
            SizedBox(width: 10),
            Text(
              'Pulso operativo',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            Spacer(),
            Status(status: 'ACTUALIZADO'),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Indicadores calculados directamente desde la operación del TPS.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            PulseStat(
              icon: Icons.local_shipping_outlined,
              value: c('activeTrips'),
              label: 'Viajes activos',
              color: aqua,
            ),
            PulseStat(
              icon: Icons.assignment_turned_in_outlined,
              value: c('closedManifests'),
              label: 'Manifiestos cerrados',
              color: const Color(0xFF8ED6F4),
            ),
            PulseStat(
              icon: Icons.report_gmailerrorred_outlined,
              value: c('openIncidents'),
              label: 'Incidencias abiertas',
              color: const Color(0xFFF29279),
            ),
            PulseStat(
              icon: Icons.account_balance_wallet_outlined,
              value: c('pendingBalances'),
              label: 'Saldos por conciliar',
              color: yellow,
            ),
          ],
        ),
      ],
    ),
  );
}

class PulseStat extends StatelessWidget {
  const PulseStat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 210,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: navy,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: color.withValues(alpha: .38)),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(label, style: const TextStyle(color: muted, fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );
}

class StatusStrip extends StatelessWidget {
  const StatusStrip({super.key});

  @override
  Widget build(BuildContext context) => Surface(
    child: LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 690;
        final steps = const [
          ('01', 'RECIBIDA', yellow),
          ('02', 'ASIGNADA', aqua),
          ('03', 'EN TRÁNSITO', Color(0xFF8ED6F4)),
          ('04', 'DISPONIBLE', Color(0xFFB6B3F7)),
          ('05', 'ENTREGADA', aqua),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cadena de custodia',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            const Text(
              'El estado visible resume el último evento. El historial conserva todo el recorrido.',
              style: TextStyle(color: muted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            compact
                ? Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final step in steps)
                        _StateToken(
                          number: step.$1,
                          label: step.$2,
                          color: step.$3,
                        ),
                    ],
                  )
                : Row(
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        Expanded(
                          child: _StateToken(
                            number: steps[i].$1,
                            label: steps[i].$2,
                            color: steps[i].$3,
                          ),
                        ),
                        if (i < steps.length - 1)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 7),
                            child: Icon(
                              Icons.chevron_right,
                              color: aqua,
                              size: 19,
                            ),
                          ),
                      ],
                    ],
                  ),
          ],
        );
      },
    ),
  );
}

class _StateToken extends StatelessWidget {
  const _StateToken({
    required this.number,
    required this.label,
    required this.color,
  });
  final String number;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(
      color: navy,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: color.withValues(alpha: .55)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          number,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}

class Metric extends StatelessWidget {
  const Metric({
    super.key,
    required this.value,
    required this.label,
    required this.detail,
    required this.color,
  });
  final int value;
  final String label, detail;
  final Color color;
  @override
  Widget build(BuildContext c) => Container(
    width: 230,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: blue,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: .42)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: TextStyle(
            color: color,
            fontSize: 42,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            letterSpacing: 1,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 7),
        Text(detail, style: const TextStyle(color: muted, fontSize: 13)),
      ],
    ),
  );
}

class Recent extends StatelessWidget {
  const Recent({super.key, required this.recent, required this.onSelect});
  final List<Map> recent;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext c) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Guías recientes',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Estado actualizado desde los eventos de custodia.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 18),
        const Divider(color: Color(0xFF36536E)),
        for (final s in recent)
          InkWell(
            onTap: () => onSelect('${s['code']}'),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
              child: Row(
                children: [
                  const Icon(Icons.local_shipping_outlined, color: aqua),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s['code']}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${s['route']}',
                          style: const TextStyle(color: muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Status(status: '${s['status'] ?? 'RECIBIDA'}'),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'Selecciona una guía para abrir su ficha completa.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}

class Process extends StatelessWidget {
  const Process({super.key, required this.onNew});
  final VoidCallback onNew;
  @override
  Widget build(BuildContext c) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recorrido del TPS',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 18),
        for (final e in const [
          ('01', 'Recepción y tarifa'),
          ('02', 'Cobro'),
          ('03', 'Despacho y arribo'),
          ('04', 'Entrega'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                Text(
                  e.$1,
                  style: const TextStyle(
                    color: aqua,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 14),
                Text(e.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: onNew,
          icon: const Icon(Icons.add),
          label: const Text('Registrar guía'),
          style: FilledButton.styleFrom(
            backgroundColor: yellow,
            foregroundColor: navy,
          ),
        ),
      ],
    ),
  );
}

class Register extends StatefulWidget {
  const Register({super.key, required this.api, required this.onCreated});
  final Api api;
  final Future<void> Function() onCreated;
  @override
  State<Register> createState() => _RegisterState();
}

class _RegisterState extends State<Register> {
  final form = GlobalKey<FormState>();
  final sender = TextEditingController(text: 'Remitente demostración'),
      sdoc = TextEditingController(text: 'DEMO-001'),
      recipient = TextEditingController(text: 'Destinatario demostración'),
      rdoc = TextEditingController(text: 'DEMO-002'),
      desc = TextEditingController(text: 'Paquete de demostración'),
      weight = TextEditingController(text: '8.5');
  String origin = 'La Paz', dest = 'Cochabamba';
  bool sending = false;
  bool quoting = false;
  String? result;
  String? quoteError;
  Map<String, dynamic>? tariff;
  String paymentMode = 'ORIGEN';
  @override
  void dispose() {
    for (final x in [sender, sdoc, recipient, rdoc, desc, weight]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> calculateQuote() async {
    final kg = double.tryParse(weight.text.replaceAll(',', '.'));
    if (kg == null || kg <= 0 || kg > 30 || origin == dest) {
      setState(() {
        tariff = null;
        quoteError =
            'Elige una ruta distinta e ingresa un peso entre 0.1 y 30 kg.';
      });
      return;
    }
    setState(() {
      quoting = true;
      quoteError = null;
    });
    try {
      final quote = widget.api.isPublicDemo
          ? DemoStore.quote(origin: origin, destination: dest, weightKg: kg)
          : await widget.api.quote(
              origin: origin,
              destination: dest,
              weightKg: kg,
            );
      if (mounted) setState(() => tariff = quote);
    } catch (e) {
      if (mounted) {
        setState(() {
          tariff = null;
          quoteError =
              'No fue posible calcular la tarifa. Verifica la API local.';
        });
      }
    } finally {
      if (mounted) setState(() => quoting = false);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) {
      return;
    }
    final kg = double.tryParse(weight.text.replaceAll(',', '.'));
    if (kg == null) return;
    setState(() => sending = true);
    final request = <String, dynamic>{
      'origin': origin,
      'destination': dest,
      'paymentMode': paymentMode,
      'sender': {'name': sender.text, 'document': sdoc.text},
      'recipient': {'name': recipient.text, 'document': rdoc.text},
      'package': {'description': desc.text, 'weightKg': kg},
    };
    try {
      if (widget.api.isPublicDemo) {
        final quote =
            tariff ??
            DemoStore.quote(origin: origin, destination: dest, weightKg: kg);
        final r = DemoStore.create({...request, 'fee': quote['fee']});
        await widget.onCreated();
        if (mounted) {
          setState(
            () => result =
                'Guía ${r['code']} registrada. ${paymentMode == 'ORIGEN' ? 'El remitente pagó Bs ${((r['fee'] as num?) ?? 0).toStringAsFixed(2)} y se emitió el comprobante.' : 'Quedó un saldo pendiente de Bs ${((r['fee'] as num?) ?? 0).toStringAsFixed(2)} para cobrar al destinatario.'}',
          );
        }
        return;
      }
      final r = await widget.api.create(request);
      await widget.onCreated();
      if (mounted) {
        setState(
          () => result =
              'Guía ${r['code']} creada con estado RECIBIDA. ${paymentMode == 'ORIGEN' ? 'Cobro del remitente confirmado.' : 'Saldo pendiente del destinatario registrado.'}',
        );
      }
    } catch (_) {
      final quote =
          tariff ??
          DemoStore.quote(origin: origin, destination: dest, weightKg: kg);
      final r = DemoStore.create({...request, 'fee': quote['fee']});
      await widget.onCreated();
      if (mounted) {
        setState(
          () => result =
              'Guía ${r['code']} creada en modo presentación. ${paymentMode == 'ORIGEN' ? 'Cobro del remitente confirmado.' : 'Saldo pendiente del destinatario: Bs ${((r['fee'] as num?) ?? 0).toStringAsFixed(2)}.'}',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext c) => Frame(
    eyebrow: 'Recepción',
    title: 'Registrar una nueva guía',
    subtitle:
        'La API crea la guía, el bulto y el primer evento en una transacción.',
    caseId: 'CU-01 + CU-02',
    child: Surface(
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Section(n: '01', t: 'Partes y ruta'),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (c, b) => Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  Input(
                    controller: sender,
                    label: 'Nombre del remitente',
                    width: b.maxWidth > 800 ? 300 : b.maxWidth,
                  ),
                  Input(
                    controller: sdoc,
                    label: 'Documento del remitente',
                    width: b.maxWidth > 800 ? 220 : b.maxWidth,
                  ),
                  Input(
                    controller: recipient,
                    label: 'Nombre del destinatario',
                    width: b.maxWidth > 800 ? 300 : b.maxWidth,
                  ),
                  Input(
                    controller: rdoc,
                    label: 'Documento del destinatario',
                    width: b.maxWidth > 800 ? 220 : b.maxWidth,
                  ),
                  Route(
                    label: 'Origen',
                    value: origin,
                    onChanged: (v) => setState(() {
                      origin = v!;
                      tariff = null;
                    }),
                    width: 220,
                  ),
                  Route(
                    label: 'Destino',
                    value: dest,
                    onChanged: (v) => setState(() {
                      dest = v!;
                      tariff = null;
                    }),
                    width: 220,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            const Section(n: '02', t: 'Bulto y confirmación'),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (c, b) => Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  Input(
                    controller: desc,
                    label: 'Descripción del bulto',
                    width: b.maxWidth > 800 ? 440 : b.maxWidth,
                  ),
                  Input(
                    controller: weight,
                    label: 'Peso cobrable (kg)',
                    width: 210,
                    keyboard: TextInputType.number,
                    onChanged: (_) => setState(() => tariff = null),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            const Section(n: '03', t: 'Tarifa vigente y costo de envío'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: quoting ? null : calculateQuote,
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(quoting ? 'Calculando…' : 'Calcular tarifa'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: aqua,
                    side: const BorderSide(color: aqua),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 17,
                    ),
                  ),
                ),
                if (tariff != null) TariffQuote(data: tariff!),
              ],
            ),
            if (quoteError != null) ...[
              const SizedBox(height: 12),
              Notice(text: quoteError!, color: const Color(0xFFF29279)),
            ],
            const SizedBox(height: 30),
            const Section(n: '04', t: 'Responsable del pago'),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'ORIGEN',
                  icon: Icon(Icons.payments_outlined),
                  label: Text('Paga remitente ahora'),
                ),
                ButtonSegment(
                  value: 'DESTINO',
                  icon: Icon(Icons.account_balance_wallet_outlined),
                  label: Text('Saldo pendiente destino'),
                ),
              ],
              selected: {paymentMode},
              onSelectionChanged: (v) => setState(() => paymentMode = v.first),
            ),
            const SizedBox(height: 14),
            Notice(
              text: paymentMode == 'ORIGEN'
                  ? 'Pago de origen: el remitente cancela el total al registrar. Se guarda el comprobante y la guía queda sin saldo.'
                  : 'Pago de destino: la guía viaja con saldo pendiente. El destinatario debe cancelarlo antes de confirmar la entrega.',
              color: paymentMode == 'ORIGEN' ? aqua : yellow,
            ),
            const SizedBox(height: 24),
            if (result != null)
              Notice(
                text: result!,
                color: result!.startsWith('Guía')
                    ? aqua
                    : const Color(0xFFF29279),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: sending ? null : submit,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(sending ? 'Registrando…' : 'Confirmar guía'),
              style: FilledButton.styleFrom(
                backgroundColor: yellow,
                foregroundColor: navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 17,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Piloto: hasta 30 kg por bulto. En esta página pública la tarifa usa la tabla vigente de demostración; la versión local la consulta en PostgreSQL.',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  );
}

class TariffQuote extends StatelessWidget {
  const TariffQuote({super.key, required this.data});
  final Map<String, dynamic> data;
  double n(String key) => (data[key] as num?)?.toDouble() ?? 0;
  String money(String key) => 'Bs ${n(key).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) => Container(
    width: 520,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: navy,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: aqua.withValues(alpha: .55)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.verified_outlined, color: aqua),
            SizedBox(width: 9),
            Text(
              'Tarifa vigente asignada',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('${data['route']}', style: const TextStyle(color: muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            Text(
              'Base: ${money('baseAmount')}',
              style: const TextStyle(color: muted),
            ),
            Text(
              'Incluye: ${n('includedKg')} kg',
              style: const TextStyle(color: muted),
            ),
            Text(
              'Adicional: ${money('additionalKgAmount')}/kg',
              style: const TextStyle(color: muted),
            ),
          ],
        ),
        if (n('extraKg') > 0) ...[
          const SizedBox(height: 7),
          Text(
            'Peso adicional: ${n('extraKg').toStringAsFixed(2)} kg',
            style: const TextStyle(color: yellow, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Costo estimado  ${money('fee')}',
          style: const TextStyle(
            color: yellow,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class Track extends StatefulWidget {
  const Track({super.key, required this.api, required this.initialCode});
  final Api api;
  final String initialCode;
  @override
  State<Track> createState() => _TrackState();
}

class _TrackState extends State<Track> {
  late final TextEditingController code;
  Map<String, dynamic>? shipment;
  String? error;
  String? hint;
  bool demoMode = false;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    code = TextEditingController(text: widget.initialCode);
    WidgetsBinding.instance.addPostFrameCallback((_) => find());
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> find() async {
    setState(() {
      loading = true;
      error = null;
      hint = null;
      shipment = null;
      demoMode = false;
    });
    try {
      shipment = await widget.api.track(code.text.trim());
    } catch (_) {
      final local = DemoStore.track(code.text.trim());
      if (local == null) {
        error = 'No encontramos esa guía en la demostración. Prueba ENC000000001, ENC000000002 o ENC000000003.';
      } else {
        shipment = local;
        demoMode = true;
        hint = 'Vista de presentación local. Usa “Avanzar custodia” para simular el siguiente hito.';
      }
    }
    if (mounted) setState(() => loading = false);
  }

  void advance() {
    final current = shipment;
    if (current == null) return;
    setState(() {
      shipment = DemoStore.advance('${current['code']}');
      hint = shipment?['status'] == 'ENTREGADA'
          ? 'Entrega simulada completada. La guía conserva todo su historial de custodia.'
          : 'Estado actualizado en la demostración. El panel también reflejará el cambio al actualizarse.';
    });
  }

  @override
  Widget build(BuildContext c) => Frame(
    eyebrow: 'Seguimiento autorizado',
    title: 'Rastrear una encomienda',
    subtitle:
        'Consulta el estado actual y el historial de custodia de una guía.',
    caseId: 'CU-06 · Consultar guía',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Surface(
          child: LayoutBuilder(
            builder: (c, b) => Wrap(
              spacing: 14,
              runSpacing: 14,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Input(
                  controller: code,
                  label: 'Código de guía',
                  width: b.maxWidth > 580 ? 340 : b.maxWidth,
                ),
                FilledButton.icon(
                  onPressed: loading ? null : find,
                  icon: const Icon(Icons.search),
                  label: Text(loading ? 'Consultando…' : 'Consultar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: aqua,
                    foregroundColor: navy,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 17,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (error != null) Notice(text: error!, color: const Color(0xFFF29279)),
        if (hint != null) ...[
          Notice(text: hint!, color: aqua),
          const SizedBox(height: 16),
        ],
        if (shipment != null)
          TrackResult(
            data: shipment!,
            showAdvance: demoMode,
            onAdvance: advance,
          ),
      ],
    ),
  );
}

class TrackResult extends StatelessWidget {
  const TrackResult({
    super.key,
    required this.data,
    required this.showAdvance,
    required this.onAdvance,
  });
  final Map<String, dynamic> data;
  final bool showAdvance;
  final VoidCallback onAdvance;
  String value(Object? item) => item == null || '$item'.isEmpty ? '—' : '$item';
  String money(Object? item) {
    final amount = item is num ? item.toDouble() : double.tryParse('$item');
    return amount == null ? '—' : 'Bs ${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext c) {
    final events = (data['events'] as List?)?.cast<Map>() ?? const [];
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data['code'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${data['route'] ?? ''}',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
              Status(status: '${data['status'] ?? ''}'),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Ficha completa del envío',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              DetailItem(
                icon: Icons.person_outline,
                label: 'Remitente',
                value: value(data['senderName']),
                color: aqua,
              ),
              DetailItem(
                icon: Icons.person_pin_circle_outlined,
                label: 'Destinatario',
                value: value(data['recipientName']),
                color: const Color(0xFF8ED6F4),
              ),
              DetailItem(
                icon: Icons.inventory_2_outlined,
                label: 'Bulto',
                value: value(data['packageDescription']),
                color: yellow,
              ),
              DetailItem(
                icon: Icons.scale_outlined,
                label: 'Peso cobrable',
                value: '${value(data['weightKg'])} kg',
                color: const Color(0xFFB6B3F7),
              ),
              DetailItem(
                icon: Icons.receipt_long_outlined,
                label: 'Costo de envío',
                value: money(data['fee']),
                color: yellow,
              ),
              DetailItem(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Saldo actual',
                value: money(data['balance']),
                color: (data['balance'] is num && (data['balance'] as num) > 0)
                    ? const Color(0xFFF29279)
                    : aqua,
              ),
              DetailItem(
                icon: Icons.payments_outlined,
                label: 'Modalidad de cobro',
                value: value(data['paymentMode']).replaceAll('_', ' '),
                color: const Color(0xFFF0A85A),
              ),
              DetailItem(
                icon: Icons.schedule_outlined,
                label: 'Registro',
                value: value(data['createdAt']),
                color: muted,
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Divider(color: Color(0xFF36536E)),
          const SizedBox(height: 12),
          const Text(
            'Historial de custodia',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          for (final e in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.circle, size: 11, color: aqua),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${e['type'] ?? 'EVENTO'}\n${e['at'] ?? ''} · ${e['agency'] ?? ''}',
                      style: const TextStyle(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          if (showAdvance && data['status'] != 'ENTREGADA') ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onAdvance,
              icon: const Icon(Icons.double_arrow),
              label: const Text('Avanzar custodia'),
              style: FilledButton.styleFrom(
                backgroundColor: yellow,
                foregroundColor: navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DetailItem extends StatelessWidget {
  const DetailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
  final IconData icon;
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 245,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: navy,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: .3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: muted, fontSize: 11)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    ),
  );
}

class Operations extends StatefulWidget {
  const Operations({super.key, required this.onChanged});
  final Future<void> Function() onChanged;

  @override
  State<Operations> createState() => _OperationsState();
}

class _OperationsState extends State<Operations> {
  String active = 'CU-03';
  String code = 'ENC000000003';
  String? feedback;
  bool difference = false;
  int completed = 0;
  bool completedFlow = false;

  Map<String, dynamic>? get shipment => DemoStore.track(code);
  String get route => '${shipment?['route'] ?? 'Guía no encontrada'}';

  List<String> get steps => switch (active) {
    'CU-03' => const [
      'Consultar guía y saldo actual',
      'Capturar monto y medio de cobro',
      'Verificar pago y evitar duplicidad',
      'Confirmar cobro',
      'Emitir comprobante',
    ],
    'CU-04' => const [
      'Elegir viaje activo',
      'Seleccionar guías RECIBIDAS',
      'Asignar y contar bultos',
      'Revisar manifiesto',
      'Cerrar manifiesto y registrar salida',
    ],
    'CU-05' => const [
      'Abrir manifiesto en destino',
      'Contar bultos por guía',
      'Registrar diferencias si existen',
      'Confirmar conciliación de arribo',
    ],
    'CU-07' => const [
      'Consultar guía disponible',
      'Acreditar al receptor',
      'Verificar saldo y bloqueo',
      'Obtener constancia',
      'Confirmar entrega',
      'Emitir constancia',
    ],
    _ => const [
      'Elegir tipo de incidencia',
      'Describir hecho y evidencia',
      'Asignar responsable y bloqueo',
      'Registrar resolución o estado en revisión',
    ],
  };

  Future<void> refresh(String message) async {
    await widget.onChanged();
    if (mounted) {
      setState(() {
        feedback = message;
        completedFlow = true;
      });
    }
  }

  Future<void> continueFlow() async {
    if (completed < steps.length) {
      setState(() {
        completed++;
        feedback =
            'Paso $completed de ${steps.length} validado: ${steps[completed - 1]}.';
      });
      return;
    }
    await run();
  }

  void resetFlow() => setState(() {
    completed = 0;
    completedFlow = false;
    feedback = null;
    difference = false;
  });

  Future<void> run() async {
    final item = shipment;
    if (item == null) return;
    if (active == 'CU-03') {
      final balance = (item['balance'] as num?)?.toDouble() ?? 0;
      if (balance <= 0) {
        setState(
          () => feedback = 'Esta guía no tiene saldo pendiente de cobro.',
        );
        return;
      }
      DemoStore.collect(code);
      await refresh(
        'Cobro en efectivo registrado y comprobante emitido para $code.',
      );
    } else if (active == 'CU-04') {
      if (item['status'] != 'RECIBIDA') {
        setState(() => feedback = 'Solo se pueden despachar guías RECIBIDAS.');
        return;
      }
      DemoStore.setStatus(code, 'ASIGNADA', agency: route.split(' → ').first);
      DemoStore.setStatus(
        code,
        'EN_TRANSITO',
        agency: route.split(' → ').first,
      );
      await refresh('Manifiesto M-2026-001 cerrado: $code quedó EN TRÁNSITO.');
    } else if (active == 'CU-05') {
      if (item['status'] != 'EN_TRANSITO') {
        setState(() => feedback = 'El arribo exige una guía EN TRÁNSITO.');
        return;
      }
      if (difference) {
        DemoStore.setStatus(code, 'EN_REVISION', note: 'Diferencia de arribo');
        await refresh(
          'Se abrió una incidencia por diferencia; la guía quedó EN REVISIÓN.',
        );
      } else {
        DemoStore.setStatus(code, 'DISPONIBLE');
        await refresh('Arribo conciliado: $code está DISPONIBLE para entrega.');
      }
    } else if (active == 'CU-07') {
      if (item['status'] != 'DISPONIBLE') {
        setState(
          () => feedback = 'La entrega exige una guía DISPONIBLE en destino.',
        );
        return;
      }
      if (((item['balance'] as num?)?.toDouble() ?? 0) > 0) {
        setState(
          () => feedback =
              'Hay saldo pendiente. Registra el cobro antes de entregar.',
        );
        return;
      }
      DemoStore.setStatus(code, 'ENTREGADA');
      await refresh('Entrega confirmada y constancia emitida para $code.');
    } else if (active == 'CU-08') {
      DemoStore.setStatus(code, 'EN_REVISION', note: 'Incidencia registrada');
      await refresh(
        'Incidencia registrada: expediente en revisión y custodia bloqueada.',
      );
    }
  }

  @override
  Widget build(BuildContext c) {
    const cases = [
      ('CU-03', 'Registrar cobro', Icons.payments_outlined),
      ('CU-04', 'Despachar manifiesto', Icons.local_shipping_outlined),
      ('CU-05', 'Verificar arribo', Icons.fact_check_outlined),
      ('CU-07', 'Confirmar entrega', Icons.assignment_turned_in_outlined),
      ('CU-08', 'Gestionar incidencia', Icons.report_gmailerrorred_outlined),
    ];
    final copy = switch (active) {
      'CU-03' => (
        'Caja y saldo',
        'Consulta la guía, verifica el monto y registra el cobro sin duplicarlo.',
      ),
      'CU-04' => (
        'Manifiesto de salida',
        'Selecciona una guía recibida, asígnala y registra su salida de viaje.',
      ),
      'CU-05' => (
        'Arribo y conciliación',
        'Cuenta bultos, registra diferencias y confirma la conciliación en destino.',
      ),
      'CU-07' => (
        'Entrega con constancia',
        'Acredita al receptor, valida el saldo y confirma la entrega.',
      ),
      _ => (
        'Incidencias de custodia',
        'Registra evidencia, bloquea la operación si procede y deja el expediente trazable.',
      ),
    };
    return Frame(
      eyebrow: 'Operación de agencias',
      title: copy.$1,
      subtitle: copy.$2,
      caseId: '$active · ${cases.firstWhere((e) => e.$1 == active).$2}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final item in cases)
                ChoiceChip(
                  label: Text('${item.$1}  ${item.$2}'),
                  selected: active == item.$1,
                  onSelected: (_) => setState(() {
                    active = item.$1;
                    completed = 0;
                    completedFlow = false;
                    feedback = null;
                    difference = false;
                  }),
                  avatar: Icon(
                    item.$3,
                    size: 17,
                    color: active == item.$1 ? navy : aqua,
                  ),
                  selectedColor: yellow,
                  labelStyle: TextStyle(
                    color: active == item.$1 ? navy : paper,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Section(n: 'OPERACIÓN', t: 'Guía y validaciones'),
                const SizedBox(height: 16),
                SelectGuide(
                  value: code,
                  onChanged: (v) => setState(() {
                    code = v!;
                    completed = 0;
                    completedFlow = false;
                    feedback = null;
                  }),
                ),
                const SizedBox(height: 14),
                _ShipmentSummary(item: shipment),
                const SizedBox(height: 16),
                FlowCommand(
                  caseId: active,
                  current: completed,
                  total: steps.length,
                  instruction: completedFlow
                      ? 'Operación finalizada. La trazabilidad de la guía ya fue actualizada.'
                      : completed < steps.length
                      ? steps[completed]
                      : 'Todo está validado. Confirma la operación para registrar el resultado.',
                ),
                if (active == 'CU-05') ...[
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Registrar diferencia de arribo'),
                    subtitle: const Text(
                      'Activa la incidencia en vez de confirmar disponibilidad.',
                      style: TextStyle(color: muted),
                    ),
                    value: difference,
                    onChanged: (v) => setState(() {
                      difference = v;
                      completed = 0;
                      completedFlow = false;
                    }),
                    activeTrackColor: const Color(0xFFF29279),
                  ),
                ],
                if (active == 'CU-08') ...[
                  const SizedBox(height: 12),
                  const DemoField(
                    label: 'Hecho y evidencia',
                    width: 520,
                    value: 'Diferencia detectada durante la verificación.',
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: completedFlow ? null : continueFlow,
                  icon: Icon(
                    active == 'CU-08'
                        ? Icons.report_outlined
                        : Icons.check_circle_outline,
                  ),
                  label: Text(
                    completedFlow
                        ? 'Caso de uso finalizado'
                        : completed < steps.length
                        ? 'Validar paso ${completed + 1}: ${steps[completed]}'
                        : switch (active) {
                            'CU-03' => 'Registrar cobro y emitir comprobante',
                            'CU-04' => 'Cerrar manifiesto y despachar',
                            'CU-05' =>
                              difference
                                  ? 'Abrir incidencia de arribo'
                                  : 'Confirmar conciliación',
                            'CU-07' => 'Confirmar entrega y emitir constancia',
                            _ => 'Registrar incidencia',
                          },
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: yellow,
                    foregroundColor: navy,
                  ),
                ),
                if (feedback != null) ...[
                  const SizedBox(height: 16),
                  Notice(
                    text: feedback!,
                    color:
                        feedback!.contains('exige') ||
                            feedback!.contains('saldo')
                        ? const Color(0xFFF29279)
                        : aqua,
                  ),
                ],
                if (completedFlow) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: resetFlow,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reiniciar simulación del caso'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SelectGuide extends StatelessWidget {
  const SelectGuide({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext c) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: const InputDecoration(labelText: 'Guía de trabajo'),
    dropdownColor: blue,
    items: [
      for (final s in DemoStore.shipments)
        DropdownMenuItem(
          value: '${s['code']}',
          child: Text('${s['code']} · ${s['status']}'),
        ),
    ],
    onChanged: onChanged,
  );
}

class _ShipmentSummary extends StatelessWidget {
  const _ShipmentSummary({required this.item});
  final Map<String, dynamic>? item;
  @override
  Widget build(BuildContext c) {
    if (item == null) {
      return const Notice(
        text: 'Guía no disponible.',
        color: Color(0xFFF29279),
      );
    }
    final balance = (item!['balance'] as num?)?.toDouble() ?? 0;
    return Container(
      width: 620,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: navy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF36536E)),
      ),
      child: Wrap(
        spacing: 22,
        runSpacing: 10,
        children: [
          Text('${item!['route']}', style: const TextStyle(color: muted)),
          Status(status: '${item!['status']}'),
          Text(
            'Saldo: Bs ${balance.toStringAsFixed(2)}',
            style: TextStyle(
              color: balance > 0 ? yellow : aqua,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class Management extends StatefulWidget {
  const Management({super.key});
  @override
  State<Management> createState() => _ManagementState();
}

class _ManagementState extends State<Management> {
  String active = 'CU-09';
  bool generated = false;
  bool saved = false;
  @override
  Widget build(BuildContext c) {
    final reporting = active == 'CU-10';
    return Frame(
      eyebrow: reporting ? 'Jefatura y control' : 'Catálogos y auditoría',
      title: reporting
          ? 'Reporte operativo del piloto'
          : 'Administrar agencias, rutas y tarifas',
      subtitle: reporting
          ? 'Genera un corte reproducible por agencia y periodo para decisiones operativas.'
          : 'Los cambios sensibles exigen sesión de administrador y dejan un registro de auditoría.',
      caseId: reporting ? 'CU-10 · Emitir reporte' : 'CU-09 · Administrar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'CU-09',
                icon: Icon(Icons.tune_outlined),
                label: Text('CU-09 Administración'),
              ),
              ButtonSegment(
                value: 'CU-10',
                icon: Icon(Icons.bar_chart_outlined),
                label: Text('CU-10 Reportes'),
              ),
            ],
            selected: {active},
            onSelectionChanged: (v) => setState(() {
              active = v.first;
              generated = false;
              saved = false;
            }),
          ),
          const SizedBox(height: 18),
          Surface(
            child: reporting
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Section(
                        n: 'REPORTE',
                        t: 'Corte por agencia y periodo',
                      ),
                      const SizedBox(height: 14),
                      const Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          DemoField(
                            label: 'Desde',
                            width: 180,
                            value: '01/12/2026',
                          ),
                          DemoField(
                            label: 'Hasta',
                            width: 180,
                            value: '01/12/2026',
                          ),
                          DemoField(
                            label: 'Agencia',
                            width: 220,
                            value: 'Todas las agencias',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () => setState(() => generated = true),
                        icon: const Icon(Icons.assessment_outlined),
                        label: const Text('Generar reporte'),
                        style: FilledButton.styleFrom(
                          backgroundColor: yellow,
                          foregroundColor: navy,
                        ),
                      ),
                      if (generated) ...[
                        const SizedBox(height: 18),
                        const Notice(
                          text: 'Reporte generado: operación por estado, saldos pendientes e incidencias. Vista lista para exportación.',
                          color: aqua,
                        ),
                        const SizedBox(height: 12),
                        const StatusStrip(),
                      ],
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Section(
                        n: 'CATÁLOGO',
                        t: 'Tarifa vigente de demostración',
                      ),
                      const SizedBox(height: 14),
                      const Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          DemoField(
                            label: 'Ruta',
                            width: 250,
                            value: 'La Paz → Cochabamba',
                          ),
                          DemoField(
                            label: 'Base (Bs)',
                            width: 160,
                            value: '20.00',
                          ),
                          DemoField(
                            label: 'Kg incluidos',
                            width: 160,
                            value: '5',
                          ),
                          DemoField(
                            label: 'Adicional por kg (Bs)',
                            width: 200,
                            value: '2.00',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () => setState(() => saved = true),
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Guardar versión de tarifa'),
                        style: FilledButton.styleFrom(
                          backgroundColor: yellow,
                          foregroundColor: navy,
                        ),
                      ),
                      if (saved) ...[
                        const SizedBox(height: 16),
                        const Notice(
                          text: 'Versión preparada para revisión: se registró la auditoría de cambio en la demostración.',
                          color: aqua,
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class Access extends StatefulWidget {
  const Access({super.key});
  @override
  State<Access> createState() => _AccessState();
}

class _AccessState extends State<Access> {
  bool signedIn = false;
  String role = 'Agente de recepción';
  @override
  Widget build(BuildContext c) => Frame(
    eyebrow: signedIn ? 'Sesión activa' : 'Control de acceso',
    title: signedIn ? 'Permisos cargados para $role' : 'Iniciar sesión del TPS',
    subtitle: 'El acceso está limitado al rol y a la agencia asignada; la clave no se expone en el prototipo.',
    caseId: 'CU-11 · Iniciar sesión',
    child: Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Section(n: 'ACCESO', t: 'Credenciales y rol'),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: role,
            decoration: const InputDecoration(labelText: 'Rol de demostración'),
            dropdownColor: blue,
            items: const [
              DropdownMenuItem(
                value: 'Agente de recepción',
                child: Text('Agente de recepción · La Paz'),
              ),
              DropdownMenuItem(value: 'Cajero', child: Text('Cajero · La Paz')),
              DropdownMenuItem(
                value: 'Operaciones destino',
                child: Text('Operaciones destino · Cochabamba'),
              ),
              DropdownMenuItem(
                value: 'Administrador',
                child: Text('Administrador · Jefatura'),
              ),
            ],
            onChanged: (v) => setState(() => role = v!),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => setState(() => signedIn = !signedIn),
            icon: Icon(signedIn ? Icons.logout : Icons.login),
            label: Text(
              signedIn ? 'Cerrar sesión de demostración' : 'Ingresar con rol',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: yellow,
              foregroundColor: navy,
            ),
          ),
          const SizedBox(height: 16),
          Notice(
            text: signedIn
                ? 'Sesión iniciada: $role. Se aplican permisos por agencia y rol.'
                : 'La sesión de demostración permite recorrer los casos de uso sin exponer credenciales.',
            color: signedIn ? aqua : muted,
          ),
        ],
      ),
    ),
  );
}

class FlowCommand extends StatelessWidget {
  const FlowCommand({
    super.key,
    required this.caseId,
    required this.current,
    required this.total,
    required this.instruction,
  });
  final String caseId, instruction;
  final int current, total;

  @override
  Widget build(BuildContext context) {
    final done = current >= total;
    final progress = total == 0 ? 0.0 : current.clamp(0, total) / total;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [aqua.withValues(alpha: .18), const Color(0xFF102D4A)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: aqua.withValues(alpha: .42)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: box.maxWidth > 600 ? 460 : box.maxWidth,
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: done ? aqua : yellow,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      done ? Icons.verified_rounded : Icons.bolt_rounded,
                      color: navy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          done ? 'Operación preparada' : 'Siguiente acción',
                          style: const TextStyle(
                            color: aqua,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: .7,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          instruction,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 185,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    done
                        ? 'VALIDACIONES LISTAS'
                        : 'PASO ${current + 1} DE $total',
                    style: const TextStyle(
                      color: paper,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: .7,
                    ),
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      minHeight: 7,
                      value: progress,
                      color: done ? aqua : yellow,
                      backgroundColor: navy,
                    ),
                  ),
                  const SizedBox(height: 7),
                  InkWell(
                    onTap: () => ProcedureSheet.show(context, caseId),
                    child: const Text(
                      'Ver procedimiento completo',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProcedureSheet extends StatelessWidget {
  const ProcedureSheet({super.key, required this.caseId});
  final String caseId;

  static const procedures = <String, List<String>>{
    'CU-01': [
      'Identificar al remitente y registrar sus datos de contacto.',
      'Registrar destinatario, origen, destino y descripción del bulto.',
      'Validar que los campos obligatorios y el peso del piloto sean correctos.',
      'Crear la guía y guardar el primer evento de recepción.',
    ],
    'CU-02': [
      'Seleccionar una ruta habilitada y el peso cobrable.',
      'Consultar la tarifa vigente registrada para la ruta.',
      'Calcular base, peso incluido y excedente cuando corresponda.',
      'Mostrar el flete, la versión de tarifa y el responsable del pago.',
    ],
    'CU-03': [
      'Consultar la guía y verificar el saldo pendiente.',
      'Registrar monto, medio de pago y referencia de cobro.',
      'Validar que el cobro no esté duplicado.',
      'Confirmar el pago y emitir el comprobante.',
    ],
    'CU-04': [
      'Elegir el viaje activo y las guías recibidas.',
      'Asignar cada guía y verificar el conteo de bultos.',
      'Revisar el manifiesto antes del cierre.',
      'Cerrar el manifiesto y registrar la salida en tránsito.',
    ],
    'CU-05': [
      'Abrir el manifiesto recibido en la agencia de destino.',
      'Verificar el conteo y estado de los bultos.',
      'Registrar diferencias cuando existan y proteger la custodia.',
      'Confirmar la conciliación y habilitar la guía para entrega.',
    ],
    'CU-06': [
      'Ingresar el código de guía autorizado.',
      'Consultar el estado actual de la encomienda.',
      'Mostrar el historial cronológico de eventos y agencias.',
    ],
    'CU-07': [
      'Consultar una guía disponible en la agencia de destino.',
      'Acreditar al receptor con su documento.',
      'Verificar que no haya saldo pendiente ni bloqueo.',
      'Confirmar la entrega y emitir la constancia.',
    ],
    'CU-08': [
      'Seleccionar tipo de incidencia y registrar el hecho.',
      'Adjuntar la evidencia y clasificar la afectación.',
      'Bloquear o derivar la guía cuando corresponda.',
      'Registrar responsable, seguimiento y resolución.',
    ],
    'CU-09': [
      'Seleccionar el catálogo: agencia, ruta, usuario o tarifa.',
      'Registrar o editar datos con vigencia y validaciones.',
      'Confirmar el cambio sensible con autorización.',
      'Guardar la versión y su auditoría.',
    ],
    'CU-10': [
      'Elegir tipo de reporte, periodo y agencia.',
      'Aplicar filtros sobre la operación registrada.',
      'Revisar totales de guías, saldos e incidencias.',
      'Emitir el reporte para jefatura.',
    ],
    'CU-11': [
      'Ingresar credenciales del usuario.',
      'Verificar que el usuario esté activo.',
      'Cargar su rol y agencia autorizada.',
      'Abrir la sesión y dejar registro de acceso.',
    ],
  };

  static void show(BuildContext context, String caseId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProcedureSheet(caseId: caseId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ids = RegExp(r'CU-\\d{2}')
        .allMatches(caseId)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();
    return SafeArea(
      top: false,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 650),
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
        decoration: const BoxDecoration(
          color: Color(0xFF0A213D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'PROCEDIMIENTO DEL CASO DE USO',
                style: TextStyle(
                  color: aqua,
                  letterSpacing: 1,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                ids.join('  ·  '),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              for (final id in ids) ...[
                if (ids.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Text(
                      id,
                      style: const TextStyle(
                        color: yellow,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                for (final entry
                    in (procedures[id] ?? const <String>[]).indexed)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF123554),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF36536E)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFF1C5476),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${entry.$1 + 1}',
                            style: const TextStyle(
                              color: yellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(entry.$2)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CaseWatermark extends StatelessWidget {
  const CaseWatermark({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext c) => Container(
    constraints: const BoxConstraints(maxWidth: 220),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: aqua.withValues(alpha: .08),
      border: Border.all(color: aqua.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label.toUpperCase(),
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: aqua,
        fontSize: 9,
        letterSpacing: .7,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class DemoField extends StatelessWidget {
  const DemoField({
    super.key,
    required this.label,
    required this.value,
    required this.width,
  });
  final String label, value;
  final double width;
  @override
  Widget build(BuildContext c) => SizedBox(
    width: width,
    child: TextFormField(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
    ),
  );
}

class Scope extends StatelessWidget {
  const Scope({super.key});
  @override
  Widget build(BuildContext c) => Frame(
    eyebrow: 'Alcance y límites',
    title: 'Un piloto controlado',
    subtitle: 'El sistema diseña trazabilidad para el servicio terrestre entre agencias piloto. No representa una operación en producción.',
    caseId: 'TPS · Alcance del piloto',
    child: Wrap(
      spacing: 18,
      runSpacing: 18,
      children: const [
        ScopeBlock(
          title: 'Incluye',
          color: aqua,
          items: [
            'Recepción y tarifa',
            'Cobro interno y saldo',
            'Manifiestos, despacho y arribo',
            'Entrega, incidencias y reportes',
          ],
        ),
        ScopeBlock(
          title: 'Excluye',
          color: yellow,
          items: [
            'Traslado internacional y cadena de frío',
            'Mercancías peligrosas y seguros automáticos',
            'Distribución domiciliaria, GPS, banco y factura fiscal',
            'Transbordos parciales y cobro por cuenta del remitente',
          ],
        ),
        ScopeBlock(
          title: 'Validar en piloto',
          color: Color(0xFFF29279),
          items: [
            'Tiempos de atención',
            'Diferencias de custodia',
            'Recuperación de respaldos',
            'Aceptación de usuarios',
          ],
        ),
      ],
    ),
  );
}

class ScopeBlock extends StatelessWidget {
  const ScopeBlock({
    super.key,
    required this.title,
    required this.color,
    required this.items,
  });
  final String title;
  final Color color;
  final List<String> items;
  @override
  Widget build(BuildContext c) => Container(
    width: 340,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: blue,
      borderRadius: BorderRadius.circular(16),
      border: Border(top: BorderSide(color: color, width: 4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 16),
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•', style: TextStyle(color: color)),
                const SizedBox(width: 8),
                Expanded(child: Text(s, style: const TextStyle(height: 1.3))),
              ],
            ),
          ),
      ],
    ),
  );
}

class Surface extends StatelessWidget {
  const Surface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) => Container(
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1A4A6A), Color(0xFF102F4D), Color(0xFF0E2945)],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFF456985)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x55000000),
          blurRadius: 26,
          offset: Offset(0, 14),
        ),
      ],
    ),
    child: child,
  );
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext c) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      border: Border(left: BorderSide(color: color, width: 4)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, height: 1.35, fontWeight: FontWeight.w600),
    ),
  );
}

class Status extends StatelessWidget {
  const Status({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext c) {
    final col = status == 'ENTREGADA'
        ? aqua
        : status == 'PENDIENTE_CONCILIACION'
        ? const Color(0xFFF29279)
        : yellow;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: col.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: col.withValues(alpha: .65)),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(color: col, fontWeight: FontWeight.bold, fontSize: 11),
      ),
    );
  }
}

class Section extends StatelessWidget {
  const Section({super.key, required this.n, required this.t});
  final String n, t;
  @override
  Widget build(BuildContext c) => Row(
    children: [
      Text(
        n,
        style: const TextStyle(color: aqua, fontWeight: FontWeight.bold),
      ),
      const SizedBox(width: 12),
      Text(
        t,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
    ],
  );
}

class Input extends StatelessWidget {
  const Input({
    super.key,
    required this.controller,
    required this.label,
    required this.width,
    this.keyboard,
    this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final double width;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext c) => SizedBox(
    width: width,
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      onChanged: onChanged,
      validator: (v) =>
          v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: navy,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF36536E)),
        ),
      ),
    ),
  );
}

class Route extends StatelessWidget {
  const Route({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.width,
  });
  final String label, value;
  final ValueChanged<String?> onChanged;
  final double width;
  @override
  Widget build(BuildContext c) => SizedBox(
    width: width,
    child: DropdownButtonFormField<String>(
      initialValue: value,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: navy,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: const [
        'La Paz',
        'Cochabamba',
        'Santa Cruz',
      ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
    ),
  );
}
