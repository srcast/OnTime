import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/dates_helper.dart';
import 'package:on_time/services/configs_service.dart';
import 'package:on_time/services/points_service.dart';
import 'package:on_time/viewmodel/home_page_vm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HomePageVM vm;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    final configsService = ConfigsService(db);
    await configsService.ensureConfigExists();
    vm = HomePageVM(PointsService(db), configsService);
  });

  tearDown(() async {
    vm.dispose();
    await db.close();
  });

  test('Ao iniciar consegue ir para o dia anterior', () async {
    vm.changeDate('-');
    await Future.delayed(const Duration(milliseconds: 1500)); // timer ticks

    final yesterday = DatesHelper.getDatetimeToday().subtract(
      const Duration(days: 1),
    );
    expect(DatesHelper.getSessionFromDate(vm.date), yesterday);
    expect(vm.timerVisible, false);
  });

  group('Acoes sobre pontos', () {
    final today = DatesHelper.getDatetimeToday();
    final pastDay = DatesHelper.addDays(today, -3);
    DateTime at(DateTime day, int hour) =>
        DateTime(day.year, day.month, day.day, hour);

    setUp(() => ConfigsService(db).updateHourValueBase(10));

    test('Registar hoje mostra os pontos e o resumo do dia', () async {
      await vm.addPoint(at(today, 8));
      await vm.addPoint(at(today, 12));

      expect(vm.points.length, 2);
      expect(vm.sessionMinutes, 240);
      expect(vm.sessionProfit, 40);
      expect(vm.timerVisible, true);
    });

    test('Registar noutro dia mostra esse dia e para o relogio', () async {
      await vm.addPoint(at(pastDay, 9));
      await vm.addPoint(at(pastDay, 17));

      expect(DatesHelper.getSessionFromDate(vm.date), pastDay);
      expect(vm.timerVisible, false);
      expect(vm.points.length, 2);
      expect(vm.sessionMinutes, 480);
      expect(vm.sessionProfit, 80);
      expect(vm.hourValueBase, 10);
    });

    test('Editar e apagar atualizam o resumo', () async {
      await vm.addPoint(at(pastDay, 9));
      await vm.addPoint(at(pastDay, 17));

      await vm.updatePoint(vm.points[1], at(pastDay, 13));
      expect(vm.points.map((p) => p.date.hour), [9, 13]);
      expect(vm.sessionMinutes, 240);

      await vm.deletePoint(vm.points[1]);
      expect(vm.points.length, 1);
      expect(vm.sessionMinutes, 0);
    });

    test('Erro ao gravar nao rebenta e nao mostra dados falsos', () async {
      await db.close();

      await vm.addPoint(at(pastDay, 9)); // must not throw

      expect(vm.points, isEmpty);
      expect(vm.sessionMinutes, 0);
    });
  });

  group('Meia-noite', () {
    final day3 = DateTime(2026, 11, 3);
    final day4 = DateTime(2026, 11, 4);

    late DateTime clock;
    late HomePageVM nightVm;

    setUp(() async {
      final configsService = ConfigsService(db);
      await configsService.updateHourValueBase(10);
      clock = DateTime(2026, 11, 3, 23, 59, 59);
      nightVm = HomePageVM(PointsService(db), configsService, now: () => clock);
      await nightVm.addPoint(DateTime(2026, 11, 3, 22));
    });

    tearDown(() => nightVm.dispose());

    Future<void> passMidnight() async {
      clock = DateTime(2026, 11, 4, 0, 30);
      await Future.delayed(const Duration(milliseconds: 1200)); // timer tick
    }

    List<int> hours() => nightVm.points.map((p) => p.date.hour).toList();

    test('O ecra passa para o dia novo sem acoes', () async {
      expect(hours(), [22]);

      await passMidnight();

      expect(DatesHelper.getSessionFromDate(nightVm.date), day4);
      expect(nightVm.timerVisible, true);
      expect(nightVm.points, isEmpty);
      expect(nightVm.sessionMinutes, 0);
    });

    test('Aviso de turno em curso entre as 00h e a saida', () async {
      expect(nightVm.ongoingShiftSince, isNull); // still the same day

      await passMidnight();
      expect(nightVm.ongoingShiftSince, DateTime(2026, 11, 3, 22));

      clock = DateTime(2026, 11, 4, 7, 1); // more than 9h -> forgotten
      expect(nightVm.ongoingShiftSince, isNull);

      clock = DateTime(2026, 11, 4, 2);
      await nightVm.addPoint(clock);
      expect(nightVm.ongoingShiftSince, isNull); // checked out
    });

    test('Saida depois das 00h conta para a vespera', () async {
      await passMidnight();
      clock = DateTime(2026, 11, 4, 2);
      await nightVm.addPoint(clock);

      // today: the point is shown, the totals are of the day before
      expect(hours(), [2]);
      expect(nightVm.points.single.sessionId, '20261103');
      expect(nightVm.sessionMinutes, 0);
      expect(nightVm.sessionProfit, 0);

      // day before: shows the point after 00h too
      await nightVm.selectDate(day3);
      expect(hours(), [22, 2]);
      expect(nightVm.sessionMinutes, 240);
      expect(nightVm.sessionProfit, 40);
    });

    test('Editar a saida do dia seguinte mantem o dia no ecra', () async {
      await nightVm.addPoint(DateTime(2026, 11, 4, 2));
      clock = DateTime(2026, 11, 4, 12);
      await nightVm.selectDate(day3);

      await nightVm.updatePoint(nightVm.points[1], DateTime(2026, 11, 4, 3));

      expect(DatesHelper.getSessionFromDate(nightVm.date), day3);
      expect(hours(), [22, 3]);
      expect(nightVm.sessionMinutes, 300);
    });

    test('Voltar ao separador depois das 00h mostra o dia atual', () async {
      nightVm.timerRunning(false); // left the home tab
      clock = DateTime(2026, 11, 4, 0, 30);

      await nightVm.resume();

      expect(DatesHelper.getSessionFromDate(nightVm.date), day4);
      expect(nightVm.points, isEmpty);
    });

    test('Voltar ao separador mantem o dia escolhido', () async {
      clock = DateTime(2026, 11, 5, 9);
      await nightVm.selectDate(day3);
      nightVm.timerRunning(false);

      await nightVm.resume();

      expect(DatesHelper.getSessionFromDate(nightVm.date), day3);
      expect(nightVm.timerVisible, false);
    });
  });
}
