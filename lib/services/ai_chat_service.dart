import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// State global singleton untuk Mediva AI Assistant.
///
/// Menyimpan riwayat chat dan status request di level aplikasi sehingga
/// proses pengiriman & penerimaan jawaban AI tetap berjalan di latar belakang
/// meskipun bottom sheet ditutup/dikecilkan.
class AiChatService extends ChangeNotifier {
  AiChatService._();

  static final AiChatService instance = AiChatService._();

  static const Map<String, String> _initialGreeting = {
    'sender': 'ai',
    'message':
        'Halo! Saya Mediva AI 🤖. Ada keluhan penyakit atau ingin mencari obat apa hari ini?',
  };

  final List<Map<String, String>> _messages = [
    Map<String, String>.from(_initialGreeting),
  ];

  bool _isSending = false;
  String? _errorMessage;
  bool _isSheetOpen = false;
  bool _hasUnreadReply = false;

  List<Map<String, String>> get messages => List.unmodifiable(_messages);
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  bool get isSheetOpen => _isSheetOpen;
  bool get hasUnreadReply => _hasUnreadReply;

  /// Tandai apakah bottom sheet sedang terbuka atau ditutup/dikecilkan.
  void setSheetOpen(bool open) {
    if (_isSheetOpen == open && (!open || !_hasUnreadReply)) {
      return;
    }
    _isSheetOpen = open;
    if (open) {
      _hasUnreadReply = false;
    }
    notifyListeners();
  }

  /// Hapus pesan error terakhir pada panel chat.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Reset sesi chat (misalnya saat user logout).
  void clearSession() {
    _messages
      ..clear()
      ..add(Map<String, String>.from(_initialGreeting));
    _isSending = false;
    _errorMessage = null;
    _hasUnreadReply = false;
    notifyListeners();
  }

  /// Kirim pertanyaan ke Backend AI (`POST /api/ai/chat`).
  /// Request tetap berjalan sampai selesai meski bottom sheet ditutup.
  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    final priorMessages = _messages.length > 1
        ? _messages.sublist(1)
        : <Map<String, String>>[];
    final recentMessages = priorMessages.length > 20
        ? priorMessages.sublist(priorMessages.length - 20)
        : priorMessages;
    final historyPayload = recentMessages
        .map(
          (m) => {
            'role': m['sender'] == 'user' ? 'user' : 'assistant',
            'content': m['message'] ?? '',
          },
        )
        .where((m) => m['content']!.trim().isNotEmpty)
        .toList();

    _messages.add({'sender': 'user', 'message': text});
    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await ApiService.sendAiChat(
        message: text,
        history: historyPayload,
      );

      if (result.success && result.data != null) {
        final reply = result.data!['reply']?.toString().trim() ?? '';
        final disclaimer = result.data!['disclaimer']?.toString().trim() ?? '';
        final showDisclaimer = result.data!['show_disclaimer'] != false;
        final lowerReply = reply.toLowerCase();
        final alreadyHasNote = lowerReply.contains('catatan:') ||
            lowerReply.contains('perhatian:') ||
            lowerReply.contains('bukan pengganti diagnosis') ||
            (disclaimer.isNotEmpty && reply.contains(disclaimer));
        final fullMessage = (showDisclaimer &&
                disclaimer.isNotEmpty &&
                reply.isNotEmpty &&
                !alreadyHasNote)
            ? '$reply\n\nCatatan: $disclaimer'
            : reply;

        _messages.add({
          'sender': 'ai',
          'message': fullMessage.isNotEmpty
              ? fullMessage
              : 'Maaf, saya belum dapat memberikan jawaban saat ini.',
        });

        if (!_isSheetOpen) {
          _hasUnreadReply = true;
        }
      } else {
        _errorMessage = result.message;
        if (!_isSheetOpen) {
          _hasUnreadReply = true;
        }
      }
    } catch (e) {
      debugPrint('Error AiChatService.sendMessage: $e');
      _errorMessage = 'Gagal terhubung ke layanan Mediva AI.';
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}
