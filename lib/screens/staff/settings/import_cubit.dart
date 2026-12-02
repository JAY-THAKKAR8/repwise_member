import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'import_repository.dart';

class ImportField {
  final String key, label;
  final RegExp guess;
  const ImportField(this.key, this.label, this.guess);
}

final importFields = [
  ImportField('name', 'Name', RegExp('name', caseSensitive: false)),
  ImportField('phone', 'Mobile', RegExp('phone|mobile|contact', caseSensitive: false)),
  ImportField('email', 'Email', RegExp('email|e-mail', caseSensitive: false)),
  ImportField('planName', 'Plan', RegExp('plan|package', caseSensitive: false)),
  ImportField('start', 'Start date', RegExp('start|from|join', caseSensitive: false)),
  ImportField('end', 'End date', RegExp('end|expir|to|valid', caseSensitive: false)),
  ImportField('due', 'Due (₹)', RegExp('due|balance|pending', caseSensitive: false)),
];

const importBatchSize = 200;

List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"' && i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (ch == '"') {
        quoted = false;
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == ',' || ch == '\t') {
      row.add(cell.toString().trim());
      cell = StringBuffer();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString().trim());
      if (row.any((x) => x.isNotEmpty)) rows.add(row);
      row = [];
      cell = StringBuffer();
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString().trim());
  if (row.any((x) => x.isNotEmpty)) rows.add(row);
  return rows;
}

String _toIso(String s) {
  if (s.isEmpty) return '';
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return s;
  final m = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})$').firstMatch(s);
  if (m == null) return '';
  var y = m.group(3)!;
  if (y.length == 2) y = '20$y';
  return '$y-${m.group(2)!.padLeft(2, '0')}-${m.group(1)!.padLeft(2, '0')}';
}

class ImportState extends Equatable {
  final List<List<String>> rows;
  final Map<String, int> map;
  final Map<int, Map<String, dynamic>> results;
  final bool importing;
  final int done;
  final int total;

  const ImportState({
    this.rows = const [],
    this.map = const {},
    this.results = const {},
    this.importing = false,
    this.done = 0,
    this.total = 0,
  });

  List<String> get header => rows.isNotEmpty ? rows.first : [];
  List<List<String>> get body => rows.length > 1 ? rows.sublist(1) : [];

  List<Map<String, dynamic>> get mapped => body.map((r) {
        String cell(String key) {
          final i = map[key];
          return (i != null && i < r.length) ? r[i] : '';
        }

        return {
          'name': cell('name'),
          'phone': cell('phone'),
          'email': cell('email'),
          'planName': cell('planName'),
          'start': _toIso(cell('start')),
          'end': _toIso(cell('end')),
          'due': double.tryParse(cell('due').replaceAll(RegExp(r'[^\d.]'), '')) ?? 0,
        };
      }).toList();

  ImportState copyWith({
    List<List<String>>? rows,
    Map<String, int>? map,
    Map<int, Map<String, dynamic>>? results,
    bool? importing,
    int? done,
    int? total,
  }) {
    return ImportState(
      rows: rows ?? this.rows,
      map: map ?? this.map,
      results: results ?? this.results,
      importing: importing ?? this.importing,
      done: done ?? this.done,
      total: total ?? this.total,
    );
  }

  @override
  List<Object?> get props => [rows, map, results, importing, done, total];
}

class ImportCubit extends Cubit<ImportState> {
  final ImportRepository _repo;
  ImportCubit(this._repo) : super(const ImportState());

  Future<void> pickFile() async {
    final bytes = await _repo.pickCsvBytes();
    if (bytes == null) return;
    final text = String.fromCharCodes(bytes);
    final rows = parseCsv(text);
    final header = rows.isNotEmpty ? rows.first : <String>[];
    final map = <String, int>{};
    for (final f in importFields) {
      final i = header.indexWhere((h) => f.guess.hasMatch(h));
      if (i >= 0) map[f.key] = i;
    }
    emit(state.copyWith(rows: rows, map: map, results: const {}));
  }

  void setColumn(String fieldKey, int? column) {
    final map = {...state.map};
    if (column == null) {
      map.remove(fieldKey);
    } else {
      map[fieldKey] = column;
    }
    emit(state.copyWith(map: map));
  }

  Future<void> runImport(List<int> indices) async {
    emit(state.copyWith(importing: true, total: indices.length, done: 0));
    final mapped = state.mapped;
    for (var start = 0; start < indices.length; start += importBatchSize) {
      final batchIdx = indices.sublist(start, (start + importBatchSize).clamp(0, indices.length));
      List<dynamic> batchResults;
      try {
        batchResults = await _repo.importBatch(batchIdx.map((i) => mapped[i]).toList());
      } on ApiError catch (e) {
        batchResults = batchIdx.map((_) => {'ok': false, 'error': e.message}).toList();
      }
      final results = {...state.results};
      for (var j = 0; j < batchIdx.length; j++) {
        results[batchIdx[j]] = (batchResults[j] as Map).cast<String, dynamic>();
      }
      emit(state.copyWith(results: results, done: (start + importBatchSize).clamp(0, indices.length)));
    }
    emit(state.copyWith(importing: false));
  }
}
