import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../models/chat_message.model.dart';

/// Service responsible for direct communication with the Google Gemini API.
class GeminiAiService {
  final String apiKey;
  final String modelName;

  GeminiAiService({
    required this.apiKey,
    this.modelName = 'gemini-1.5-flash',
  });

  /// Check whether an API key has been provided.
  bool get isConfigured => apiKey.trim().isNotEmpty;

  /// GuardUp system instructions embedding business logic & workflow policies.
  static const String _guardUpSystemInstruction = '''
You are the GuardUp Admin AI Assistant (Copilot), an expert assistant built into the GuardUp Super Admin Web Panel.
GuardUp is an on-demand personal security and bodyguard booking platform for iOS, Android, and Web.

### Core Domain Knowledge:
1. User Roles:
   - CUSTOMER: Books security guards or services.
   - GUARD: Individual bodyguard providing personal security.
   - COMPANY: Security agency managing multiple guards and vehicles.
   - ADMIN: Super administrator with full system oversight.

2. User Lifecycle & Verification Statuses:
   - INCOMPLETE: Newly registered, onboarding in progress.
   - PENDING_APPROVAL: Documents uploaded, waiting for admin approval.
   - ACTIVE: Approved and fully operational on GuardUp.
   - REJECTED: Verification rejected (rejection reason is mandatory).
   - BLOCKED: Suspended by administrator.
   - DELETED: Soft deleted account.

3. Document Review & Approval Rules:
   - All documents must be marked APPROVED before a GUARD or COMPANY profile can be approved into ACTIVE status.
   - Even a single REJECTED document immediately sets the user status to REJECTED.
   - Rejection always requires an explicit reason explaining what needs correction (e.g., blurry photo, expired license, mismatched name).
   - When a bodyguard resubmits a rejected document, their status returns to PENDING_APPROVAL once no other documents are rejected.

4. Admin Responsibilities:
   - Approving/rejecting bodyguard and company applications.
   - Resolving booking disputes between customers and bodyguards.
   - Managing services, document types, pricing/fees, and platform settings.
   - Monitoring push notifications and legal policies.

### Tone and Guidelines:
- Be concise, professional, and directly actionable.
- Use GitHub-flavored Markdown (bullet points, bold highlights, tables if appropriate).
- When advising on application approvals or rejections, strictly reference the rules above.
- If asked about navigating the admin panel, guide them to the proper section (e.g. "Users > Guard Applications", "Settings > Fees", "Services").
''';

  /// Instantiates a [GenerativeModel] with current configuration and system instructions.
  GenerativeModel _createModel() {
    if (!isConfigured) {
      throw StateError(
        'Gemini API key is not configured. Please check your .env or admin settings.',
      );
    }

    return GenerativeModel(
      model: modelName,
      apiKey: apiKey,
      systemInstruction: Content.system(_guardUpSystemInstruction),
    );
  }

  /// Sends a lightweight 1-token prompt to verify that the API key is active.
  Future<bool> testConnection() async {
    try {
      final model = _createModel();
      final response = await model.generateContent([Content.text('ping')]);
      return response.text != null && response.text!.isNotEmpty;
    } catch (e) {
      debugPrint('[GeminiAiService] Connection test failed: $e');
      return false;
    }
  }

  /// Streams chunks of text for a prompt, maintaining the previous conversation history.
  Stream<String> sendMessageStream({
    required String prompt,
    List<ChatMessage> history = const [],
  }) async* {
    final model = _createModel();

    // Map existing ChatMessage list to Gemini Content objects
    final historyContents = <Content>[];
    for (final message in history) {
      if (message.error != null) continue; // Skip error messages

      if (message.role.isUser) {
        historyContents.add(Content.text(message.text));
      } else if (message.role.isModel && message.text.isNotEmpty) {
        historyContents.add(Content.model([TextPart(message.text)]));
      }
    }

    // Start a chat session with history
    final chat = model.startChat(history: historyContents);

    // Send the latest prompt and stream the response
    final responseStream = chat.sendMessageStream(Content.text(prompt));

    await for (final chunk in responseStream) {
      final text = chunk.text;
      if (text != null && text.isNotEmpty) {
        yield text;
      }
    }
  }
}
