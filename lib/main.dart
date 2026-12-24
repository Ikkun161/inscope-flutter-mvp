import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Модель данных
// ---------------------------------------------------------------------------

enum ReqType { br, fr, nfr, dr }
enum ReqStatus { draft, review, approved, archived }
enum Importance { must, should, could }
enum Role { lead, analyst, viewer }

String typeLabel(ReqType t) {
  switch (t) {
    case ReqType.br:
      return 'BR';
    case ReqType.fr:
      return 'FR';
    case ReqType.nfr:
      return 'NFR';
    case ReqType.dr:
      return 'DR';
  }
}

String statusLabel(ReqStatus s) {
  switch (s) {
    case ReqStatus.draft:
      return 'Черновик';
    case ReqStatus.review:
      return 'На утверждении';
    case ReqStatus.approved:
      return 'Утверждено';
    case ReqStatus.archived:
      return 'Архив';
  }
}

String importanceLabel(Importance i) {
  switch (i) {
    case Importance.must:
      return 'Обязательно';
    case Importance.should:
      return 'Важно';
    case Importance.could:
      return 'Желательно';
  }
}

String roleLabel(Role r) {
  switch (r) {
    case Role.lead:
      return 'Лид';
    case Role.analyst:
      return 'Аналитик';
    case Role.viewer:
      return 'Наблюдатель';
  }
}

class Requirement {
  final int id;
  String title;
  String description;
  ReqType type;
  ReqStatus status;
  Importance importance;
  final String author;
  final List<String> versions;
  final List<int> links;

  Requirement({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.status,
    required this.importance,
    required this.author,
    List<String>? versions,
    List<int>? links,
  })  : versions = versions ?? <String>['v1'],
        links = links ?? <int>[];
}

/// Простое хранилище в памяти: достаточно для демонстрации MVP
/// без сервера. Все изменения попадают в журнал аудита.
class Store extends ChangeNotifier {
  final List<Requirement> _reqs = <Requirement>[];
  final List<String> _log = <String>[];
  int _nextId = 1;
  int _failedLogins = 0;
  DateTime? _blockedUntil;

  String user = '';
  Role role = Role.lead;

  List<Requirement> get reqs => _reqs;
  List<String> get log => _log;
  bool get isViewer => role == Role.viewer;
  bool get isLead => role == Role.lead;

  String? login(String email, String password) {
    final now = DateTime.now();
    if (_blockedUntil != null && now.isBefore(_blockedUntil!)) {
      return 'Аккаунт заблокирован до $_blockedUntil';
    }
    if (password != 'demo1234') {
      _failedLogins++;
      if (_failedLogins >= 5) {
        _blockedUntil = now.add(const Duration(minutes: 15));
        _failedLogins = 0;
        return '5 неудачных попыток. Блокировка на 15 минут.';
      }
      return 'Неверный пароль. Попыток: $_failedLogins из 5';
    }
    _failedLogins = 0;
    user = email;
    _log.add('$email: вход в систему');
    notifyListeners();
    return null;
  }

  void setRole(Role r) {
    role = r;
    _log.add('${user.isEmpty ? "demo" : user}: роль → ${roleLabel(r)}');
    notifyListeners();
  }

  void seedIfEmpty() {
    if (_reqs.isNotEmpty) return;
    addReq('FR-001 Ограничение попыток входа',
        'После 5 неудачных попыток аккаунт блокируется на 15 минут',
        ReqType.fr, Importance.must);
    addReq('FR-003 Создание проекта Лидом',
        'Форма с названием и описанием; создатель становится Лидом',
        ReqType.fr, Importance.must);
    addReq('BR-01 Модель монетизации Freemium',
        'Free / Team / Enterprise; конверсия Free → Team ≥ 15 %',
        ReqType.br, Importance.must);
    addReq('NFR-01 Производительность',
        'Отклик интерфейса ≤ 2 с при 500 одновременных сессиях',
        ReqType.nfr, Importance.should);
    addReq('DR-01 Интеграция с REST API',
        'Обмен данными в формате JSON по защищённому каналу',
        ReqType.dr, Importance.could);
    addLink(1, 2);
  }

  void addReq(String title, String description, ReqType type, Importance imp) {
    if (isViewer) return;
    final r = Requirement(
      id: _nextId++,
      title: title,
      description: description,
      type: type,
      status: ReqStatus.draft,
      importance: imp,
      author: user.isEmpty ? 'demo' : user,
    );
    _reqs.add(r);
    _log.add('${r.author}: создано требование ${typeLabel(type)}-${r.id} «$title»');
    notifyListeners();
  }

  void updateReq(int id, String title, String description, Importance imp) {
    if (isViewer) return;
    final r = _reqs.firstWhere((x) => x.id == id);
    if (r.status == ReqStatus.approved && !isLead) return;
    r.title = title;
    r.description = description;
    r.importance = imp;
    r.versions.add('v${r.versions.length + 1} · ${_stamp()}');
    _log.add('${user.isEmpty ? "demo" : user}: изменено ${typeLabel(r.type)}-$id');
    notifyListeners();
  }

  void changeStatus(int id, ReqStatus next) {
    if (isViewer) return;
    final r = _reqs.firstWhere((x) => x.id == id);
    final allowed = <ReqStatus, ReqStatus>{
      ReqStatus.draft: ReqStatus.review,
      ReqStatus.review: ReqStatus.approved,
      ReqStatus.approved: ReqStatus.archived,
    };
    if (allowed[r.status] != next && !isLead) return;
    r.status = next;
    r.versions.add('v${r.versions.length + 1} · смена статуса → ${statusLabel(next)}');
    _log.add('${user.isEmpty ? "demo" : user}: статус ${typeLabel(r.type)}-$id → ${statusLabel(next)}');
    notifyListeners();
  }

  bool hasLink(int a, int b) {
    return _reqs.firstWhere((x) => x.id == a).links.contains(b);
  }

  void addLink(int a, int b) {
    if (isViewer || a == b) return;
    if (hasLink(a, b) || hasLink(b, a)) return;
    _reqs.firstWhere((x) => x.id == a).links.add(b);
    _reqs.firstWhere((x) => x.id == b).links.add(a);
    _log.add('${user.isEmpty ? "demo" : user}: связь $a ↔ $b');
    notifyListeners();
  }

  String _stamp() {
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

final Store store = Store();

void main() {
  store.seedIfEmpty();
  runApp(const InScopeApp());
}

// ---------------------------------------------------------------------------
// Приложение
// ---------------------------------------------------------------------------

class InScopeApp extends StatelessWidget {
  const InScopeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InScope MVP',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F4E79)),
      ),
      home: const LoginScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Экран входа (BRD-06)
// ---------------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(text: 'analyst@inscope.ru');
  final _pass = TextEditingController(text: 'demo1234');
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _submit() {
    final err = store.login(_email.text.trim(), _pass.text);
    if (err == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    } else {
      setState(() => _error = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Icon(Icons.track_changes, size: 56, color: Color(0xFF1F4E79)),
                  const SizedBox(height: 12),
                  const Text('InScope',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const Text('Управление требованиями и трассировка',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 24),
                  TextField(controller: _email, decoration: const InputDecoration(
                      labelText: 'Email', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                  TextField(controller: _pass, obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Пароль', border: OutlineInputBorder(),
                          helperText: 'Демо-пароль: demo1234')),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(onPressed: _submit, child: const Text('Войти')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Главный экран с навигацией
// ---------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const RequirementsPage(),
      const TracePage(),
      const AuditPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('InScope — MVP'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.all(12),
            child: AnimatedBuilder(
              animation: store,
              builder: (_, _) => Chip(
                avatar: const Icon(Icons.person, size: 18),
                label: Text('${store.user} · ${roleLabel(store.role)}'),
              ),
            ),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(Icons.description), label: 'Требования'),
          NavigationDestination(icon: Icon(Icons.account_tree), label: 'Трассировка'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Аудит'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Профиль'),
        ],
      ),
      floatingActionButton: _tab == 0 && !store.isViewer
          ? FloatingActionButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const RequirementEditPage()),
              ),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Список требований: поиск, фильтры, статусы (BRD-07…BRD-16)
// ---------------------------------------------------------------------------

class RequirementsPage extends StatefulWidget {
  const RequirementsPage({super.key});

  @override
  State<RequirementsPage> createState() => _RequirementsPageState();
}

class _RequirementsPageState extends State<RequirementsPage> {
  String _query = '';
  ReqType? _type;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) {
        final items = store.reqs.where((r) {
          final matchQuery = _query.isEmpty ||
              r.title.toLowerCase().contains(_query.toLowerCase()) ||
              r.description.toLowerCase().contains(_query.toLowerCase());
          final matchType = _type == null || r.type == _type;
          return matchQuery && matchType;
        }).toList();

        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Поиск по названию и описанию',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<ReqType?>(
                    value: _type,
                    hint: const Text('Все типы'),
                    items: <DropdownMenuItem<ReqType?>>[
                      const DropdownMenuItem<ReqType?>(value: null, child: Text('Все')),
                      ...ReqType.values.map(
                        (t) => DropdownMenuItem<ReqType?>(
                          value: t,
                          child: Text(typeLabel(t)),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _type = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('Нет требований по фильтру'))
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) => RequirementCard(req: items[i]),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class RequirementCard extends StatelessWidget {
  const RequirementCard({super.key, required this.req});

  final Requirement req;

  @override
  Widget build(BuildContext context) {
    final color = req.status == ReqStatus.approved
        ? Colors.green.shade100
        : req.status == ReqStatus.archived
            ? Colors.grey.shade300
            : Colors.blue.shade50;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: color,
      child: ListTile(
        title: Text('${typeLabel(req.type)}-${req.id} · ${req.title}'),
        subtitle: Text(
          '${statusLabel(req.status)} · ${importanceLabel(req.importance)} · '
          'связей: ${req.links.length} · версий: ${req.versions.length}',
        ),
        trailing: store.isViewer
            ? const Icon(Icons.visibility)
            : IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => RequirementEditPage(id: req.id),
                  ),
                ),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Создание / редактирование требования (BRD-07…BRD-11)
// ---------------------------------------------------------------------------

class RequirementEditPage extends StatefulWidget {
  const RequirementEditPage({super.key, this.id});

  final int? id;

  @override
  State<RequirementEditPage> createState() => _RequirementEditPageState();
}

class _RequirementEditPageState extends State<RequirementEditPage> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late ReqType _type;
  late Importance _imp;
  Requirement? _req;

  @override
  void initState() {
    super.initState();
    _req = widget.id == null
        ? null
        : store.reqs.firstWhere((x) => x.id == widget.id);
    _title = TextEditingController(text: _req?.title ?? '');
    _desc = TextEditingController(text: _req?.description ?? '');
    _type = _req?.type ?? ReqType.fr;
    _imp = _req?.importance ?? Importance.must;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) return;
    if (_req == null) {
      store.addReq(_title.text.trim(), _desc.text.trim(), _type, _imp);
    } else {
      store.updateReq(_req!.id, _title.text.trim(), _desc.text.trim(), _imp);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final locked = _req != null &&
        _req!.status == ReqStatus.approved &&
        !store.isLead;
    return Scaffold(
      appBar: AppBar(title: Text(_req == null ? 'Новое требование' : 'Редактирование')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(controller: _title, enabled: !locked,
                decoration: const InputDecoration(
                    labelText: 'Название', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _desc, enabled: !locked, maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Описание', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              children: <Widget>[
                DropdownButton<ReqType>(
                  value: _type,
                  onChanged: locked ? null : (v) => setState(() => _type = v!),
                  items: ReqType.values
                      .map((t) => DropdownMenuItem<ReqType>(
                            value: t,
                            child: Text(typeLabel(t)),
                          ))
                      .toList(),
                ),
                DropdownButton<Importance>(
                  value: _imp,
                  onChanged: locked ? null : (v) => setState(() => _imp = v!),
                  items: Importance.values
                      .map((i) => DropdownMenuItem<Importance>(
                            value: i,
                            child: Text(importanceLabel(i)),
                          ))
                      .toList(),
                ),
              ],
            ),
            if (locked)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Утверждённое требование редактирует только Лид.',
                    style: TextStyle(color: Colors.red)),
              ),
            if (_req != null) ...<Widget>[
              const SizedBox(height: 20),
              Text('Жизненный цикл: ${statusLabel(_req!.status)}',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: store.isViewer
                    ? null
                    : () {
                        final next = <ReqStatus, ReqStatus>{
                          ReqStatus.draft: ReqStatus.review,
                          ReqStatus.review: ReqStatus.approved,
                          ReqStatus.approved: ReqStatus.archived,
                        }[_req!.status];
                        if (next != null) store.changeStatus(_req!.id, next);
                        setState(() {});
                      },
                child: const Text('Перевести на следующий статус'),
              ),
              const SizedBox(height: 16),
              Text('История версий', style: Theme.of(context).textTheme.titleMedium),
              ..._req!.versions.map((v) => ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(v),
                  )),
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: locked ? null : _save, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Матрица трассировки (BRD-12…BRD-14)
// ---------------------------------------------------------------------------

class TracePage extends StatefulWidget {
  const TracePage({super.key});

  @override
  State<TracePage> createState() => _TracePageState();
}

class _TracePageState extends State<TracePage> {
  int? _a;
  int? _b;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) {
        final reqs = store.reqs;
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButton<int?>(
                      value: _a,
                      hint: const Text('Требование A'),
                      isExpanded: true,
                      items: reqs
                          .map((r) => DropdownMenuItem<int?>(
                                value: r.id,
                                child: Text('${typeLabel(r.type)}-${r.id}',
                                    overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _a = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<int?>(
                      value: _b,
                      hint: const Text('Требование B'),
                      isExpanded: true,
                      items: reqs
                          .map((r) => DropdownMenuItem<int?>(
                                value: r.id,
                                child: Text('${typeLabel(r.type)}-${r.id}',
                                    overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _b = v),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.link),
                    onPressed: store.isViewer || _a == null || _b == null
                        ? null
                        : () => store.addLink(_a!, _b!),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SingleChildScrollView(
                  child: Table(
                    border: TableBorder.all(color: Colors.grey.shade400),
                    defaultColumnWidth: const FixedColumnWidth(56),
                    children: <TableRow>[
                      TableRow(children: <Widget>[
                        const TableCell(child: SizedBox(height: 36)),
                        ...reqs.map((r) => TableCell(
                              child: Center(
                                child: Text(typeLabel(r.type),
                                    style: const TextStyle(fontSize: 11)),
                              ),
                            )),
                      ]),
                      ...reqs.map((row) => TableRow(children: <Widget>[
                            TableCell(
                              child: Center(
                                child: Text(typeLabel(row.type),
                                    style: const TextStyle(fontSize: 11)),
                              ),
                            ),
                            ...reqs.map((col) => TableCell(
                                  child: Container(
                                    height: 36,
                                    color: store.hasLink(row.id, col.id)
                                        ? const Color(0xFF1F4E79)
                                        : Colors.transparent,
                                    child: Center(
                                      child: store.hasLink(row.id, col.id)
                                          ? const Icon(Icons.check,
                                              size: 16, color: Colors.white)
                                          : const SizedBox.shrink(),
                                    ),
                                  ),
                                )),
                          ])),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Журнал аудита (BRD-17, BRD-21)
// ---------------------------------------------------------------------------

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) => store.log.isEmpty
          ? const Center(child: Text('Изменений пока нет'))
          : ListView.builder(
              itemCount: store.log.length,
              itemBuilder: (_, i) {
                final entry = store.log[store.log.length - 1 - i];
                return ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: Text(entry),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Профиль, роли и тариф (BRD-02, BRD-04, BRD-19)
// ---------------------------------------------------------------------------

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.person),
            title: Text(store.user.isEmpty ? 'Не авторизован' : store.user),
            subtitle: const Text('Тариф Free: 1 проект'),
          ),
          const Divider(),
          Text('Роль в проекте', style: Theme.of(context).textTheme.titleMedium),
          RadioGroup<Role>(
            groupValue: store.role,
            onChanged: (v) {
              if (v != null) store.setRole(v);
            },
            child: Column(
              children: Role.values.map((r) => RadioListTile<Role>(
                    title: Text(roleLabel(r)),
                    subtitle: r == Role.viewer
                        ? const Text('Только чтение, изменения запрещены')
                        : null,
                    value: r,
                  )).toList(),
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('InScope MVP'),
            subtitle: Text('Демо-версия: данные хранятся в памяти устройства.'),
          ),
        ],
      ),
    );
  }
}
