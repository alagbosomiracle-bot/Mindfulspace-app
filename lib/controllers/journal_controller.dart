import 'package:flutter/material.dart';
import '../services/journal_service.dart';

class JournalController extends ChangeNotifier {
  final JournalService _service = JournalService();

  final TextEditingController textController = TextEditingController();

  List<Map<String, dynamic>> entries = [];

  bool isLoading = false;
  bool _saving = false;
  JournalSubmission? _pendingSubmission;

  String selectedMood = "😊 Happy";

  Future<void> loadEntries() async {
    isLoading = true;
    notifyListeners();

    try {
      entries = await _service.getEntries();
    } catch (error) {
      debugPrint('Journal entry load failed (${error.runtimeType}).');
    }

    isLoading = false;
    notifyListeners();
  }

  Future<void> saveEntry() async {
    final text = textController.text.trim();
    if (text.isEmpty || _saving) return;
    final pending = _pendingSubmission;
    final submission = pending?.content == text && pending?.mood == selectedMood
        ? pending!
        : JournalSubmission(text, selectedMood);
    _pendingSubmission = submission;
    _saving = true;

    try {
      await _service.addEntry(submission);
      _pendingSubmission = null;
      if (textController.text.trim() == submission.content &&
          selectedMood == submission.mood) {
        textController.clear();
      }
      await loadEntries();
    } catch (error) {
      debugPrint('Journal entry save failed (${error.runtimeType}).');
    } finally {
      _saving = false;
    }
  }

  Future<void> deleteEntry(int id) async {
    await _service.deleteEntry(id);

    await loadEntries();
  }

  void changeMood(String mood) {
    selectedMood = mood;
    notifyListeners();
  }

  @override
  void dispose() {
    textController.dispose();
    super.dispose();
  }
}
