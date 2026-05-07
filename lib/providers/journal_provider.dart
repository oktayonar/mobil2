import 'dart:math';
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/journal_entry.dart';
import '../services/notification_service.dart';

/// Journal entry'lerinin state yönetimini sağlayan provider.
///
/// Veritabanından veri yükleme, CRUD operasyonları, arama ve
/// istatistik hesaplama işlevlerini UI katmanına sunar.
/// Tüm async operasyonlar try-catch ile korunmuştur.
class JournalProvider with ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper();
  final NotificationService _notificationService = NotificationService();

  List<JournalEntry> _entries = [];
  List<JournalEntry> _filteredEntries = [];
  bool _isLoading = false;
  bool _isInitialized = false;
  String _searchQuery = '';
  String? _errorMessage;

  // ─── Getters ───
  List<JournalEntry> get entries =>
      _searchQuery.isEmpty ? _entries : _filteredEntries;
  List<JournalEntry> get allEntries => _entries;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String get searchQuery => _searchQuery;

  /// Son hata mesajı. Hata yoksa `null` döner.
  String? get errorMessage => _errorMessage;

  /// Hata durumunu temizler.
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ─── Entry'leri Yükle ───
  /// Veritabanından tüm entry'leri yükler.
  ///
  /// Çift yükleme koruması vardır: [_isInitialized] kontrolü sayesinde
  /// birden fazla kez çağrılsa bile yalnızca ilkinde DB sorgusu yapar.
  /// Zorla yeniden yüklemek için [force] parametresini `true` yapın.
  Future<void> loadEntries({bool force = false}) async {
    if (_isInitialized && !force) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _entries = await _db.getEntries();
      _isInitialized = true;
    } catch (e) {
      _errorMessage = 'Veriler yüklenirken bir sorun oluştu.';
      debugPrint('❌ Entry yükleme hatası: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  // ─── Yeni Entry Ekle ───
  Future<void> addEntry(JournalEntry entry) async {
    try {
      final id = await _db.insertEntry(entry);
      entry.id = id;

      // Coping stratejisi kullanıldıysa sayacını artır
      if (entry.copingStrategy != null && entry.copingStrategy!.isNotEmpty) {
        await _db.incrementStrategyUsage(entry.copingStrategy!);
      }

      _entries.insert(0, entry); // En başa ekle
      notifyListeners();

      // Puan durumuna göre AI önerisi çek ve bildirim gönder
      final suggestions = await _db.getSuggestionsForScore(entry.moodScore);
      debugPrint('🤖 Mood Skoru: ${entry.moodScore}, Bulunan Öneri Sayısı: ${suggestions.length}');
      
      if (suggestions.isNotEmpty) {
        final random = Random();
        final randomSuggestion = suggestions[random.nextInt(suggestions.length)];
        debugPrint('🔔 Bildirim gönderiliyor: ${randomSuggestion.suggestionText}');
        
        // Bildirimi geçmişe kaydet (ID ile ilişkilendirerek)
        await _db.insertNotification(
          'Senin İçin Bir Önerimiz Var 🤖', 
          randomSuggestion.suggestionText,
          journalEntryId: entry.id,
        );
        
        await _notificationService.showAiSuggestionNotification(randomSuggestion.suggestionText);
      } else {
        debugPrint('⚠️ Bu skor için veritabanında öneri bulunamadı.');
      }

    } catch (e) {
      debugPrint('❌ Entry ekleme hatası: $e');
      rethrow;
    }
  }

  // ─── Entry Güncelle ───
  Future<void> updateEntry(JournalEntry entry) async {
    try {
      await _db.updateEntry(entry);
      final index = _entries.indexWhere((e) => e.id == entry.id);
      if (index != -1) {
        _entries[index] = entry;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ Entry güncelleme hatası: $e');
      rethrow;
    }
  }

  // ─── Entry Sil ───
  Future<void> deleteEntry(int id) async {
    try {
      await _db.deleteEntry(id);
      _entries.removeWhere((e) => e.id == id);
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Entry silme hatası: $e');
      rethrow;
    }
  }

  // ─── Arama ───
  Future<void> search(String query) async {
    _searchQuery = query;
    if (query.isEmpty) {
      _filteredEntries = [];
    } else {
      _filteredEntries = await _db.searchEntries(query);
    }
    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    _filteredEntries = [];
    notifyListeners();
  }

  // ─── Son N Günün Entry'leri ───
  List<JournalEntry> getRecentEntries(int days) {
    if (_entries.isEmpty) return [];
    final cutoff = DateTime.now().subtract(Duration(days: days));
    // Liste tarih sırasına göre (DESC) olduğu için takeWhile kullanılabilir
    return _entries.where((e) => e.date.isAfter(cutoff)).toList();
  }

  // ─── Bugünün Entry'si Var Mı? ───
  bool get hasTodayEntry {
    if (_entries.isEmpty) return false;
    final now = DateTime.now();
    return _entries.any((e) =>
        e.date.year == now.year &&
        e.date.month == now.month &&
        e.date.day == now.day);
  }

  // ─── Bugünün Entry'leri ───
  List<JournalEntry> get todayEntries {
    final now = DateTime.now();
    return _entries
        .where((e) =>
            e.date.year == now.year &&
            e.date.month == now.month &&
            e.date.day == now.day)
        .toList();
  }

  // ═══════════════════════════════════════════
  // İSTATİSTİK FONKSİYONLARI
  // ═══════════════════════════════════════════

  /// Bu ayın ortalama mood skoru
  Future<double> getMonthlyAverage() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    return await _db.getAverageMood(start, now);
  }

  /// Haftalık ortalamalar (son 4 hafta)
  Future<List<Map<String, dynamic>>> getWeeklyAverages() async {
    return await _db.getWeeklyAverages();
  }

  /// Günlük ortalamalar (son N gün)
  Future<List<Map<String, dynamic>>> getDailyAverages(int days) async {
    return await _db.getDailyAverages(days);
  }

  /// En sık tetikleyiciler
  Future<List<Map<String, dynamic>>> getTopTriggers({int limit = 5}) async {
    return await _db.getTopTriggers(limit: limit);
  }

  /// Toplam entry sayısı
  Future<int> getTotalCount() async {
    return await _db.getTotalEntryCount();
  }

  /// Tarih aralığına göre entry'ler (PDF rapor için)
  Future<List<JournalEntry>> getEntriesByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    return await _db.getEntriesByDateRange(start, end);
  }

  /// Streak hesapla (üst üste kaç gün kayıt yapılmış)
  /// O(n) performansıyla optimize edildi.
  int get currentStreak {
    if (_entries.isEmpty) return 0;

    // Tüm tarihleri bir Set'e alarak O(1) erişim sağlıyoruz
    final entryDates = _entries.map((e) => 
      "${e.date.year}-${e.date.month}-${e.date.day}"
    ).toSet();

    int streak = 0;
    final now = DateTime.now();
    DateTime checkDate = DateTime(now.year, now.month, now.day);

    // Eğer bugün kayıt yoksa, dünden itibaren kontrol etmeye başla
    if (!entryDates.contains("${checkDate.year}-${checkDate.month}-${checkDate.day}")) {
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    for (int i = 0; i < 365; i++) {
      final dateKey = "${checkDate.year}-${checkDate.month}-${checkDate.day}";
      if (entryDates.contains(dateKey)) {
        streak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    return streak;
  }
}
