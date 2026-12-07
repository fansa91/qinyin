// 破坏性操作「撤销」的恢复语义验收。
//
// 关注点不是 UI 长什么样，而是：撤销之后**数据是否真的回到原样**
// （顺序、内容、可播性），以及越界/重复/歌单已删这些边界不抛错。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qinyin/models/models.dart';
import 'package:qinyin/services/download_service.dart';
import 'package:qinyin/services/library_service.dart';
import 'package:qinyin/services/play_resolver.dart';
import 'package:qinyin/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'path_provider_stub.dart';

SeoTrack fakeSeo(String id) => SeoTrack(
      track: Track(id: id, name: '歌曲$id', durationMs: 213000),
      lyricRaw: '',
      streams: const [
        PlayStream(
            quality: 'higher',
            codecType: 'aac',
            bitrate: 130000,
            mainUrl: 'https://cdn.example.com/x.m4a'),
      ],
      expireAt: 9999999999,
    );

Track t(String id) => Track(id: id, name: '歌$id', durationMs: 200000);

Playlist pl(String id) => Playlist(id: id, title: '歌单$id', countTracks: 3);

Album al(String id) => Album(
      id: id,
      name: '专辑\$id',
      countTracks: 5,
      releaseDate: 0,
    );

Future<LibraryService> newLib() async {
  SharedPreferences.setMockInitialValues({});
  final lib = LibraryService();
  await lib.init();
  return lib;
}

void main() {
  group('LibraryService 撤销', () {
    test('取消收藏歌单后 restore 回原位置与原顺序', () async {
      final lib = await newLib();
      final a = pl('a'), b = pl('b'), c = pl('c');
      await lib.toggleFavPlaylist(a);
      await lib.toggleFavPlaylist(b);
      await lib.toggleFavPlaylist(c);
      // toggle 是头插，当前顺序 c,b,a
      expect(lib.favoritePlaylists.map((e) => e.id), ['c', 'b', 'a']);

      final idx = lib.favoritePlaylists.indexWhere((e) => e.id == 'b');
      expect(idx, 1);
      await lib.toggleFavPlaylist(b);
      expect(lib.favoritePlaylists.map((e) => e.id), ['c', 'a']);

      await lib.restoreFavPlaylist(b, index: idx);
      expect(lib.favoritePlaylists.map((e) => e.id), ['c', 'b', 'a'],
          reason: '撤销后回到删除前的位置，而不是插到最前');
      // 落盘同步：重启后不会丢
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonDecode(prefs.getString('fav_playlists')!) as List;
      expect(raw.map((e) => e['id']), ['c', 'b', 'a']);
    });

    test('取消收藏专辑后可恢复', () async {
      final lib = await newLib();
      final x = al('x');
      await lib.toggleFavAlbum(x);
      expect(lib.isFavAlbum('x'), isTrue);
      await lib.toggleFavAlbum(x);
      expect(lib.isFavAlbum('x'), isFalse);
      await lib.restoreFavAlbum(x, index: 0);
      expect(lib.isFavAlbum('x'), isTrue);
    });

    test('删除本地歌单后恢复整条曲目', () async {
      final lib = await newLib();
      final p = await lib.createPlaylist('我的歌单');
      await lib.addToPlaylist(p.id, t('1'));
      await lib.addToPlaylist(p.id, t('2'));
      final snapshot = lib.myPlaylists.first;
      expect(snapshot.tracks.length, 2);

      await lib.deletePlaylist(p.id);
      expect(lib.myPlaylists, isEmpty);

      await lib.restorePlaylist(snapshot, index: 0);
      expect(lib.myPlaylists.length, 1);
      expect(lib.myPlaylists.first.tracks.map((e) => e.id), ['1', '2'],
          reason: '曲目要跟着歌单一起回来');
    });

    test('移除单曲后恢复到原下标', () async {
      final lib = await newLib();
      final p = await lib.createPlaylist('p');
      for (final id in ['1', '2', '3']) {
        await lib.addToPlaylist(p.id, t(id));
      }
      await lib.removeFromPlaylist(p.id, '2');
      expect(lib.myPlaylists.first.tracks.map((e) => e.id), ['1', '3']);
      await lib.restorePlaylistTrack(p.id, t('2'), index: 1);
      expect(lib.myPlaylists.first.tracks.map((e) => e.id), ['1', '2', '3']);
    });

    test('歌单已被删时恢复单曲静默放弃，不抛错', () async {
      final lib = await newLib();
      await expectLater(lib.restorePlaylistTrack('nope', t('1')), completes);
      expect(lib.myPlaylists, isEmpty);
    });

    test('清空历史后整表恢复（保持原顺序、去重）', () async {
      final lib = await newLib();
      for (final id in ['1', '2', '3']) {
        await lib.addHistory(t(id));
      }
      // addHistory 头插 → 3,2,1
      final snapshot = lib.history.toList();
      expect(snapshot.map((e) => e.id), ['3', '2', '1']);
      await lib.clearHistory();
      expect(lib.history, isEmpty);

      await lib.restoreHistory([...snapshot, t('3')]); // 故意带重复
      expect(lib.history.map((e) => e.id), ['3', '2', '1'],
          reason: '恢复后顺序与内容同快照，重复项被吞掉');
    });

    test('恢复时下标越界夹到合法范围，不抛错', () async {
      final lib = await newLib();
      await lib.restoreFavPlaylist(pl('only'), index: 99);
      expect(lib.favoritePlaylists.length, 1);
      await lib.restoreFavAlbum(al('only'), index: -5);
      expect(lib.favoriteAlbums.length, 1);
    });

    test('重复恢复同一对象不会产生重复条目（幂等）', () async {
      final lib = await newLib();
      final p = pl('dup');
      await lib.restoreFavPlaylist(p, index: 0);
      await lib.restoreFavPlaylist(p, index: 0);
      expect(lib.favoritePlaylists.length, 1);
      await lib.restoreFavTrack(t('t'), index: 0);
      await lib.restoreFavTrack(t('t'), index: 0);
      expect(lib.favoriteTracks.length, 1);
    });
  });

  group('DownloadService 删除-暂存-撤销', () {
    test('暂存把文件移出原路径，restoreRecords 搬回并可播', () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await installTempPathProvider('qinyin_undo_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final f = File('${dir.path}/song.m4a');
      await f.writeAsBytes([9, 8, 7, 6]);

      final rec = DownloadRecord(
        trackId: 't1',
        title: '歌一',
        artist: '歌手',
        path: f.path,
        quality: 'higher',
        size: 4,
        createdAt: 1,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('download_records',
          jsonEncode([rec.toJson()]));

      final settings = SettingsService();
      await settings.init();
      final svc = DownloadService(
          PlayResolver((id) async => fakeSeo(id)), settings);
      await svc.init();
      expect(svc.isDownloaded('t1'), isTrue);

      final staged = await svc.stageFilesForDelete(['t1']);
      expect(staged.length, 1, reason: '暂存返回副本路径');
      expect(await f.exists(), isFalse, reason: '原路径文件已被移走');

      await svc.deleteRecords(['t1']);
      expect(svc.records, isEmpty);

      await svc.restoreRecords([rec], backups: staged);
      expect(svc.records.length, 1);
      expect(svc.isDownloaded('t1'), isTrue);
      expect(svc.localPathFor('t1'), f.path);
      expect(await f.readAsBytes(), [9, 8, 7, 6],
          reason: '字节内容原样回来，不是空文件');

      await svc.discardStagedFiles(staged.values);
      expect(await File(staged.values.first).exists(), isFalse,
          reason: '撤销后暂存副本要清掉');
    });

    test('暂存后放弃撤销：discardStagedFiles 清副本，记录不再认文件',
        () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await installTempPathProvider('qinyin_undo2_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final f = File('${dir.path}/x.flac');
      await f.writeAsBytes([1, 1, 1]);
      final rec = DownloadRecord(
        trackId: 't9',
        title: 'x',
        artist: 'y',
        path: f.path,
        quality: 'lossless',
        size: 3,
        createdAt: 1,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('download_records', jsonEncode([rec.toJson()]));

      final settings = SettingsService();
      await settings.init();
      final svc =
          DownloadService(PlayResolver((id) async => fakeSeo(id)), settings);
      await svc.init();

      final staged = await svc.stageFilesForDelete(['t9']);
      await svc.deleteRecords(['t9']);
      await svc.discardStagedFiles(staged.values);

      expect(svc.records, isEmpty);
      expect(svc.isDownloaded('t9'), isFalse);
      expect(await f.exists(), isFalse);
      expect(await File(staged.values.first).exists(), isFalse);
    });

    test('syncWithDisk：磁盘上消失的记录被剔除，仍在的保留', () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await installTempPathProvider('qinyin_sync_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final keep = File('${dir.path}/keep.m4a');
      await keep.writeAsBytes([1]);
      final gone = File('${dir.path}/gone.m4a');
      await gone.writeAsBytes([2]);

      DownloadRecord mk(String id, String path) => DownloadRecord(
            trackId: id,
            title: id,
            artist: 'a',
            path: path,
            quality: 'higher',
            size: 1,
            createdAt: 1,
          );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'download_records',
        jsonEncode([mk('keep', keep.path).toJson(), mk('gone', gone.path).toJson()]),
      );

      final settings = SettingsService();
      await settings.init();
      final svc =
          DownloadService(PlayResolver((id) async => fakeSeo(id)), settings);
      await svc.init();
      expect(svc.records.length, 2);

      // 模拟用户在系统文件管理器里删掉了一个
      await gone.delete();
      await svc.syncWithDisk();

      expect(svc.records.map((r) => r.trackId), ['keep'],
          reason: '只剔除文件真的不在的那条');
      expect(prefs.getString('download_records'),
          isNot(contains('gone')), reason: '校正结果要落盘');
      expect(svc.isDownloaded('keep'), isTrue);
    });

    test('syncWithDisk：全部存在时条目不变', () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await installTempPathProvider('qinyin_sync2_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final f = File('${dir.path}/a.m4a');
      await f.writeAsBytes([1]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'download_records',
        jsonEncode([
          DownloadRecord(
            trackId: 'a',
            title: 'a',
            artist: 'b',
            path: f.path,
            quality: 'higher',
            size: 1,
            createdAt: 1,
          ).toJson()
        ]),
      );
      final settings = SettingsService();
      await settings.init();
      final svc =
          DownloadService(PlayResolver((id) async => fakeSeo(id)), settings);
      await svc.init();
      await svc.syncWithDisk();
      expect(svc.records.length, 1);
    });
  });
}
