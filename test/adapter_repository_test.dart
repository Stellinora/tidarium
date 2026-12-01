import 'package:flutter_test/flutter_test.dart';
import 'package:tidarium/features/timetable/import/data/adapter_repository.dart';
import 'package:tidarium/features/timetable/import/models/school_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('内置索引能读出通用家族', () async {
    final repository = AdapterRepository();
    final schools = await repository.loadSchools();

    expect(schools, isNotEmpty);
    expect(schools.any((school) => school.id == 'zhengfang_jiaowu'), isTrue);

    final zhengfang = schools.firstWhere(
      (school) => school.id == 'zhengfang_jiaowu',
    );
    final adapters = await repository.loadAdapters(zhengfang);

    expect(adapters, isNotEmpty);
    expect(adapters.first.adapterId, 'zhengfang_01');

    final script = await repository.loadAdapterScript(
      zhengfang,
      adapters.first,
    );
    expect(script, contains('kbgrid_table_0'));
  });

  test('按校适配器也能从资产里读到脚本', () async {
    final repository = AdapterRepository();
    final schools = await repository.loadSchools();
    final perSchool = schools.where(
      (school) => !school.id.endsWith('_jiaowu') && school.id != 'GLOBAL_TOOLS',
    );

    expect(perSchool, isNotEmpty);

    var loaded = 0;
    for (final school in perSchool) {
      try {
        final adapters = await repository.loadAdapters(school);
        if (adapters.isEmpty) continue;
        final script = await repository.loadAdapterScript(
          school,
          adapters.first,
        );
        if (script.trim().isEmpty) continue;
        loaded += 1;
        if (loaded >= 3) break;
      } on AdapterRepositoryException {
        // 个别学校可能缺脚本，跳过即可——这里只验证资产能被读到。
        continue;
      }
    }

    expect(loaded, greaterThan(0));
  });

  test('缺失资源给出可读错误', () async {
    final repository = AdapterRepository();

    await expectLater(
      repository.loadAdapters(
        const SchoolEntry(
          id: 'missing',
          name: '缺失学校',
          initial: 'M',
          resourceFolder: 'missing',
        ),
      ),
      throwsA(isA<AdapterRepositoryException>()),
    );
  });
}
